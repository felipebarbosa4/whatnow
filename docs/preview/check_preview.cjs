#!/usr/bin/env node
"use strict";

// Execute the real inline application script with only the DOM surface it uses.
// This checks state transitions, not browser rendering, layout, or accessibility.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const html = fs.readFileSync(path.join(__dirname, "index.html"), "utf8");
const scripts = [...html.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script>/gi)]
  .filter((match) => !/\bsrc\s*=/.test(match[1]))
  .map((match) => match[2]);
assert.equal(scripts.length, 1, "expected one inline application script");
const application = new vm.Script(scripts[0], { filename: "index.html:inline-script" });

function attributes(markup) {
  const attrs = {};
  for (const match of markup.matchAll(/([\w-]+)(?:="([^"]*)")?/g)) {
    attrs[match[1]] = match[2] ?? "";
  }
  return attrs;
}

class Element {
  constructor(tag, attrs = {}) {
    this.tagName = tag;
    this.attributes = { ...attrs };
    this.children = [];
    this.events = new Map();
    this.hidden = Object.hasOwn(attrs, "hidden");
    this.disabled = Object.hasOwn(attrs, "disabled");
    this.checked = Object.hasOwn(attrs, "checked");
    this.value = attrs.value ?? "";
    this.textContent = "";
    this.markup = "";
  }
  setAttribute(name, value) { this.attributes[name] = String(value); }
  getAttribute(name) { return this.attributes[name] ?? null; }
  addEventListener(name, callback) {
    if (!this.events.has(name)) this.events.set(name, []);
    this.events.get(name).push(callback);
  }
  emit(name) {
    assert.ok(!this.disabled, "test attempted to activate a disabled control");
    for (const callback of this.events.get(name) ?? []) callback({ target: this });
  }
  appendChild(child) { this.children.push(child); return child; }
  replaceChildren(...children) { this.children = children; }
  focus() {}
  set innerHTML(markup) {
    this.markup = markup;
    this.children = [...markup.matchAll(/<button\b([^>]*)>([\s\S]*?)<\/button>/gi)]
      .map((match) => {
        const button = new Element("button", attributes(match[1]));
        button.textContent = match[2];
        return button;
      });
  }
  get innerHTML() { return this.markup; }
  querySelector(selector) {
    if (selector === "button") return this.children.find((el) => el.tagName === "button") ?? null;
    const action = selector.match(/^\[data-whatnow-action="([^"]+)"\]$/);
    if (action) return this.children.find((el) => el.getAttribute("data-whatnow-action") === action[1]) ?? null;
    throw new Error("Unsupported selector in focused DOM stub: " + selector);
  }
}

function loadPreview() {
  const nodes = new Map();
  for (const match of html.matchAll(/<([a-z][\w-]*)\b([^>]*\bid="[^"]+"[^>]*)>/gi)) {
    const attrs = attributes(match[2]);
    assert.ok(!nodes.has(attrs.id), "duplicate HTML id: " + attrs.id);
    nodes.set(attrs.id, new Element(match[1], attrs));
  }
  for (const match of html.matchAll(/<select\b([^>]*)>([\s\S]*?)<\/select>/gi)) {
    const attrs = attributes(match[1]);
    const options = [...match[2].matchAll(/<option\b([^>]*)>/gi)].map((option) => attributes(option[1]));
    const selected = options.find((option) => Object.hasOwn(option, "selected")) ?? options[0];
    nodes.get(attrs.id).value = selected.value;
  }
  const root = nodes.get("whatnow-preview");
  root.querySelector = (selector) => {
    assert.ok(selector.startsWith("#"), "expected an ID selector");
    const node = nodes.get(selector.slice(1));
    assert.ok(node, "missing DOM node: " + selector);
    return node;
  };
  const document = {
    getElementById: (id) => nodes.get(id) ?? null,
    createElement: (tag) => new Element(tag)
  };
  application.runInNewContext({ document, WhatNowIcons: { createIcons() {} } });
  const node = (name) => nodes.get("wn-" + name);
  return {
    node,
    click(name) {
      if (["advance", "detail", "pause", "plan", "skip"].includes(name) && !node("cue").hidden) {
        node("cue").emit("click");
      }
      node(name).emit("click");
    },
    select(name, value) { node(name).value = value; node(name).emit("change"); },
    combat(value) { node("combat").checked = value; node("combat").emit("change"); },
    current: () => node("task-title").textContent,
    list: () => node("task-list").children.map((row) => row.innerHTML).join("\n"),
    view(title) {
      const row = node("task-list").children.find((item) => item.innerHTML.includes("<h4>" + title + "</h4>"));
      assert.ok(row, "missing draft row: " + title);
      row.querySelector("button").emit("click");
    },
    detailAction(action) { node("task-detail").querySelector('[data-whatnow-action="' + action + '"]').emit("click"); }
  };
}

const weekly = "Check the current dungeon weekly";
const profession = "Review your professions";
const training = "Review available training";
const farm = "Choose a missing material to gather";
const writ = "Evaluate a Craftsman's Writ";
const page = loadPreview();

assert.equal(page.node("compact").hidden, true);
assert.equal(page.node("planner").hidden, true);
assert.equal(page.node("cue-label").textContent, "Check weekly quest");
page.click("cue");
assert.equal(page.node("compact").hidden, false);
page.click("collapse");
assert.equal(page.node("compact").hidden, true);
console.log("PASS: Auto starts with one cue and opens supporting UI on request");

// Issue #13: inspecting and reapplying a plan must not revive a completed check.
page.click("plan");
page.click("apply");
assert.equal(page.current(), weekly);
page.click("advance");
assert.equal(page.current(), profession);
page.click("detail");
assert.ok(!page.list().includes(weekly), "completed weekly was reintroduced by Why this?");
page.click("apply");
assert.equal(page.current(), profession);
assert.equal(page.node("next").textContent, training);
console.log("PASS: completed check stays excluded after Why this? and Apply (#13)");

page.click("plan");
page.view(training);
page.detailAction("pin");
page.click("apply");
assert.equal(page.current(), training);
page.click("detail");
page.click("apply");
assert.equal(page.current(), training, "pending pin was lost on a draft rebuild");
page.click("pause");
page.combat(true);
page.combat(false);
assert.equal(page.node("active").hidden, true);
assert.equal(page.node("pause-title").textContent, "Plan paused");
assert.equal(page.current(), training);
page.click("pause");
assert.equal(page.node("active").hidden, false);
page.click("advance");
assert.equal(page.current(), profession);
console.log("PASS: pending pin and manual pause survive inspection and simulated combat");

page.click("skip");
assert.equal(page.current(), farm);
page.click("plan");
assert.ok(!page.list().includes(weekly));
assert.ok(!page.list().includes(training));
assert.ok(!page.list().includes(profession), "compact deferral was lost on replan");
page.click("apply");
page.click("advance");
assert.equal(page.current(), "Preview plan finished");
assert.equal(page.node("task-sub").textContent, "3 simulated step(s) this session · no game changes");
console.log("PASS: completion count survives replans and excludes deferred checks");

page.click("plan");
page.select("focus", "gold");
assert.ok(!page.list().includes(weekly));
assert.ok(!page.list().includes(farm));
page.view(writ);
page.detailAction("defer");
assert.equal(page.node("apply").disabled, true);
assert.match(page.node("task-list").children[0].textContent, /completed or deferred/);
page.select("focus", "balanced");
assert.equal(page.node("apply").disabled, true);
page.select("focus", "gold");
assert.equal(page.node("apply").disabled, true, "detail deferral was lost on goal change");
console.log("PASS: completed and deferred identities survive goal changes and empty drafts");

const reloaded = loadPreview();
assert.equal(reloaded.current(), weekly);
reloaded.click("plan");
assert.equal(reloaded.node("apply").disabled, false);
reloaded.click("apply");
assert.equal(reloaded.current(), weekly);
assert.equal(reloaded.node("active").hidden, false);
console.log("PASS: a fresh page load resets simulation-only session state");
console.log("All state-transition checks passed. Browser rendering was not tested.");
