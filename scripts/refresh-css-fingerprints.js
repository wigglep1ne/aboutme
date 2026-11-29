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

const stylesheetReferences = new Map();
const linkPattern = /<link\b[^>]*\bhref=(?:"([^"]+)"|'([^']+)'|([^\s>]+))[^>]*>/gi;
const stylesheetPathPattern = /^(https?:\/\/[^/]+)?(\/assets\/css\/main\.min\.[a-f\d]{64}\.css)$/i;

for (const htmlFile of htmlFiles) {
  const html = fs.readFileSync(htmlFile, "utf8");
  for (const match of html.matchAll(linkPattern)) {
    const href = match[1] || match[2] || match[3];
    const pathMatch = href.match(stylesheetPathPattern);
    if (!pathMatch || stylesheetReferences.has(href)) continue;

    const cssPath = path.join(publicDir, pathMatch[2].slice(1));
    if (!fs.existsSync(cssPath)) {
      throw new Error(`Stylesheet referenced by ${htmlFile} was not found: ${cssPath}`);
    }

    const css = fs.readFileSync(cssPath);
    const digest = crypto.createHash("sha256").update(css).digest();
    const filename = `main.min.${digest.toString("hex")}.css`;
    const newCssPath = path.join(path.dirname(cssPath), filename);
    if (cssPath !== newCssPath) fs.renameSync(cssPath, newCssPath);

    const newHref = `${pathMatch[1] || ""}/assets/css/${filename}`;
    const integrity = `sha256-${digest.toString("base64")}`;
    stylesheetReferences.set(href, { newHref, integrity });
  }
}

if (stylesheetReferences.size === 0) {
  throw new Error(`No fingerprinted main stylesheet references found in ${publicDir}`);
}

for (const htmlFile of htmlFiles) {
  const html = fs.readFileSync(htmlFile, "utf8");
  const updatedHtml = html.replace(linkPattern, (tag) => {
    const hrefMatch = tag.match(/\bhref=(?:"([^"]+)"|'([^']+)'|([^\s>]+))/i);
    const href = hrefMatch && (hrefMatch[1] || hrefMatch[2] || hrefMatch[3]);
    const replacement = href && stylesheetReferences.get(href);
    if (!replacement) return tag;

    const updatedTag = tag.replace(href, replacement.newHref);
    return updatedTag.replace(
      /\bintegrity=(?:"[^"]*"|'[^']*'|[^\s>]+)/i,
      `integrity="${replacement.integrity}"`,
    );
  });

  if (updatedHtml !== html) fs.writeFileSync(htmlFile, updatedHtml);
}
