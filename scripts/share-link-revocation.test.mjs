import assert from "node:assert/strict";
import { readFileSync, readdirSync } from "node:fs";
import test from "node:test";

const sqlite = process.getBuiltinModule?.("node:sqlite");
const migrations = new URL("../migrations/", import.meta.url);
const revocationMigration = "0005_revoke_deleted_video_links.sql";

test("deleting a video revokes its specific grant and preserves other live grants", {
  skip: !sqlite && "SQLite regression requires a Node runtime with node:sqlite",
}, () => {
  const db = new sqlite.DatabaseSync(":memory:");
  try {
    db.exec("PRAGMA foreign_keys = ON");
    for (const file of readdirSync(migrations).filter((name) => name.endsWith(".sql") && name < revocationMigration).sort()) {
      db.exec(readFileSync(new URL(file, migrations), "utf8"));
    }

    db.exec(`
      INSERT INTO projects (id, owner_email, name, share_slug, created_at, updated_at)
      VALUES ('project', 'owner@example.test', 'Review', 'review', '2026-11-01', '2026-11-01');
      INSERT INTO videos (id, project_id, title, gumlet_asset_id, created_at, updated_at)
      VALUES
        ('deleted', 'project', 'Older video', 'older', '2026-11-01', '2026-11-01'),
        ('retained', 'project', 'Newer video', 'newer', '2026-11-01', '2026-11-01');
      INSERT INTO share_links (id, token, project_id, video_id, created_at, revoked_at)
      VALUES
        ('project', 'project-grant', 'project', NULL, '2026-11-01', NULL),
        ('deleted', 'deleted-grant', 'project', 'deleted', '2026-11-01', NULL),
        ('retained', 'retained-grant', 'project', 'retained', '2026-11-01', NULL),
        ('revoked', 'revoked-grant', 'project', 'deleted', '2026-11-01', '2026-11-02');
    `);

    const getLink = db.prepare("SELECT video_id, revoked_at FROM share_links WHERE id = ?");
    const listGrants = db.prepare("SELECT id, video_id, revoked_at FROM share_links ORDER BY id");
    const preexistingGrants = listGrants.all();
    db.exec(readFileSync(new URL(revocationMigration, migrations), "utf8"));
    assert.deepEqual(listGrants.all(), preexistingGrants, "installing the migration preserves existing links");

    db.exec("UPDATE videos SET title = 'Updated title' WHERE id = 'retained'");
    assert.deepEqual(listGrants.all(), preexistingGrants, "editing a video preserves links");

    db.exec("DELETE FROM videos WHERE id = 'deleted'");
    assert.equal(getLink.get("deleted").video_id, null);
    assert.ok(getLink.get("deleted").revoked_at, "the removed video's grant must be revoked");
    assert.equal(getLink.get("revoked").revoked_at, "2026-11-02");
    assert.equal(getLink.get("project").video_id, null);
    assert.equal(getLink.get("project").revoked_at, null);
    assert.equal(getLink.get("retained").video_id, "retained");
    assert.equal(getLink.get("retained").revoked_at, null);
  } finally {
    db.close();
  }
});
