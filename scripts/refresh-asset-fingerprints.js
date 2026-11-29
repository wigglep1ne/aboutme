"use strict";

const crypto = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");

const publicDir = path.resolve(process.argv[2] || "public");
const htmlFiles = [];

function collectHtmlFiles(directory) {
  for (const entry of fs.readdirSync(directory, { withFileTypes: true })) {
    const entryPath = path.join(directory, entry.name);
    if (entry.isDirectory()) {
      collectHtmlFiles(entryPath);
    } else if (entry.isFile() && entry.name.endsWith(".html")) {
      htmlFiles.push(entryPath);
    }
  }
}

collectHtmlFiles(publicDir);

const assets = [
  {
    kind: "stylesheet",
    tagPattern: /<link\b[^>]*>/gi,
    urlPattern: /\bhref=(?:"([^"]+)"|'([^']+)'|([^\s>]+))/i,
    pathPattern: /^(https?:\/\/[^/]+)?(\/assets\/css\/main\.min\.[a-f\d]{64}\.css)$/i,
    directory: "css",
    extension: "css",
  },
  {
    kind: "script",
    tagPattern: /<script\b[^>]*>/gi,
    urlPattern: /\bsrc=(?:"([^"]+)"|'([^']+)'|([^\s>]+))/i,
    pathPattern: /^(https?:\/\/[^/]+)?(\/assets\/js\/main\.min\.[a-f\d]{64}\.js)$/i,
    directory: "js",
    extension: "js",
  },
];

const assetReferences = new Map();
const foundByKind = new Map(assets.map(({ kind }) => [kind, 0]));

for (const htmlFile of htmlFiles) {
  const html = fs.readFileSync(htmlFile, "utf8");

  for (const asset of assets) {
    for (const match of html.matchAll(asset.tagPattern)) {
      const tag = match[0];
      const urlMatch = tag.match(asset.urlPattern);
      const url = urlMatch && (urlMatch[1] || urlMatch[2] || urlMatch[3]);
      const pathMatch = url && url.match(asset.pathPattern);
      if (!pathMatch || assetReferences.has(url)) continue;

      const assetPath = path.join(publicDir, pathMatch[2].slice(1));
      if (!fs.existsSync(assetPath)) {
        throw new Error(`${asset.kind} referenced by ${htmlFile} was not found: ${assetPath}`);
      }

      const contents = fs.readFileSync(assetPath);
      const digest = crypto.createHash("sha256").update(contents).digest();
      const filename = `main.min.${digest.toString("hex")}.${asset.extension}`;
      const newAssetPath = path.join(path.dirname(assetPath), filename);
      if (assetPath !== newAssetPath) fs.renameSync(assetPath, newAssetPath);

      assetReferences.set(url, {
        newUrl: `${pathMatch[1] || ""}/assets/${asset.directory}/${filename}`,
        integrity: `sha256-${digest.toString("base64")}`,
      });
      foundByKind.set(asset.kind, foundByKind.get(asset.kind) + 1);
    }
  }
}

for (const asset of assets) {
  if (foundByKind.get(asset.kind) === 0) {
    throw new Error(`No fingerprinted ${asset.kind} references found in ${publicDir}`);
  }
}

for (const htmlFile of htmlFiles) {
  const html = fs.readFileSync(htmlFile, "utf8");
  let updatedHtml = html;

  for (const asset of assets) {
    updatedHtml = updatedHtml.replace(asset.tagPattern, (tag) => {
      const urlMatch = tag.match(asset.urlPattern);
      const url = urlMatch && (urlMatch[1] || urlMatch[2] || urlMatch[3]);
      const replacement = url && assetReferences.get(url);
      if (!replacement) return tag;

      const updatedTag = tag.replace(url, replacement.newUrl);
      return updatedTag.replace(
        /\bintegrity=(?:"[^"]*"|'[^']*'|[^\s>]+)/i,
        `integrity="${replacement.integrity}"`,
      );
    });
  }

  if (updatedHtml !== html) fs.writeFileSync(htmlFile, updatedHtml);
}
