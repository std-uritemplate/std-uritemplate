import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { StdUriTemplate } from "../dist/index.mjs";

describe("StdUriTemplate", () => {
  it("expands the RFC 6570 example", () => {
    assert.equal(StdUriTemplate.expand("{?x,y}", { x: "1024", y: "768" }), "?x=1024&y=768");
  });
});
