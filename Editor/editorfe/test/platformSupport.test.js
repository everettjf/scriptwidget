import test from "node:test";
import assert from "node:assert/strict";
import { dataAPICatalog } from "../src/dataAPICatalog.js";
import { componentSupport, platformColumns, platformRow, platformSentence, platformSupport } from "../src/platformSupport.js";
import { scriptWidgetAPI } from "../src/scriptWidgetAPI.js";

test("every API is in one row and every row answers for every system", () => {
  const names = platformSupport.flatMap((row) => row.apis);
  assert.equal(new Set(names).size, names.length);
  for (const row of platformSupport) {
    for (const column of platformColumns) {
      const value = row[column.id];
      assert.ok(typeof value === "boolean" || (typeof value === "string" && value.length > 0), `${row.apis[0]} ${column.id}`);
    }
  }
});

test("the Apple columns agree with the data API catalog", () => {
  for (const item of dataAPICatalog) {
    // A method with a row of its own answers for itself; the rest follow their API's row.
    const row = platformRow(item.id) ?? platformRow(`$${item.group}`);
    assert.ok(row, item.group);
    assert.equal(row.ios !== false, item.platforms.includes("ios"), item.id);
    assert.equal(row.macos !== false, item.platforms.includes("macos"), item.id);
  }
});

test("a row reads as a sentence", () => {
  assert.deepEqual(platformSentence(platformRow("$health")), {
    yes: "iPhone and iPad, Android (Health Connect; no ring goals or stand time)",
    no: "Mac, Windows, Linux",
  });
  assert.deepEqual(platformSentence(platformRow("$storage")), {
    yes: "iPhone and iPad, Mac, Android, Windows, Linux",
    no: "",
  });
});

test("every component of the reference is in one row of the component table", () => {
  const names = componentSupport.flatMap((row) => row.components);
  assert.equal(new Set(names).size, names.length);
  for (const name of Object.keys(scriptWidgetAPI.components)) {
    assert.ok(names.includes(`<${name.toLowerCase()}>`), name);
  }
  for (const row of componentSupport) {
    for (const column of platformColumns) {
      const value = row[column.id];
      assert.ok(typeof value === "boolean" || (typeof value === "string" && value.length > 0), `${row.components[0]} ${column.id}`);
    }
  }
});
