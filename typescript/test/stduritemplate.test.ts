import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { createRequire } from "node:module";
import { StdUriTemplate } from "@std-uritemplate/std-uritemplate";

const require = createRequire(import.meta.url);

describe("StdUriTemplate", () => {
  it("expands the RFC 6570 example through the ESM package export", () => {
    assert.equal(StdUriTemplate.expand("{?x,y}", { x: "1024", y: "768" }), "?x=1024&y=768");
  });

  it("expands the RFC 6570 example through the CommonJS package export", () => {
    const { StdUriTemplate } = require("@std-uritemplate/std-uritemplate");
    assert.equal(StdUriTemplate.expand("{?x,y}", { x: "1024", y: "768" }), "?x=1024&y=768");
  });
});
