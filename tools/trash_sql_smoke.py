"""Verifica SQL di migrazione e recupero usando lo schema effettivo del progetto."""
import re
import sqlite3
from pathlib import Path
root = Path(__file__).resolve().parents[1]
schema = (root / "lib/services/database/database_schema.dart").read_text()
activities = (root / "lib/services/database/database_activities.dart").read_text()
sql = re.search(r"CREATE TABLE scadenze \(.*?\n\s*\)", schema, re.S).group(0)
assert "deleted_at TEXT" in sql
old_sql = re.sub(r",\s*deleted_at TEXT", "", sql)
assert "oldVersion < 8" in schema
assert "await _addColumnIfMissing(db, 'scadenze', 'deleted_at', 'TEXT')" in schema
assert "where: 'id = ? AND deleted_at IS NULL'" in activities
assert "where: 'id = ? AND deleted_at IS NOT NULL'" in activities
assert "where: includeTrash ? null : 'deleted_at IS NULL'" in activities

with sqlite3.connect(":memory:") as db:
    db.row_factory = sqlite3.Row
    db.execute(old_sql)
    db.execute("""insert into scadenze
       (titolo,categoria,periodicita,data_scadenza,ora_sveglia,image_path,allegato_path,note,attiva,eseguita)
       values ('Tennis','Sport','Mensile','2026-12-25','16:00','image.jpg','file.pdf','nota',1,0)""")
    db.execute("""insert into scadenze
       (titolo,categoria,periodicita,data_scadenza,ora_sveglia,attiva,eseguita)
       values ('Disattivata','Sport','Una tantum','2026-12-26','09:00',0,0)""")
    db.execute("ALTER TABLE scadenze ADD COLUMN deleted_at TEXT")
    assert db.execute("select count(*) from scadenze where deleted_at is null").fetchone()[0] == 2
    original = dict(db.execute("select * from scadenze where id=1").fetchone())
    assert db.execute("update scadenze set deleted_at=?,synced=0 where id=? and deleted_at is null",
                      ("2026-12-24T12:00:00Z", 1)).rowcount == 1
    assert db.execute("update scadenze set deleted_at=? where id=? and deleted_at is null",
                      ("2026-12-24T12:01:00Z", 1)).rowcount == 0
    assert db.execute("select id from scadenze where deleted_at is null").fetchone()[0] == 2
    assert db.execute("select id from scadenze where deleted_at is not null").fetchone()[0] == 1
    assert db.execute("update scadenze set deleted_at=null,synced=0 where id=? and deleted_at is not null",
                      (1,)).rowcount == 1
    assert dict(db.execute("select * from scadenze where id=1").fetchone()) == original
    assert db.execute("update scadenze set deleted_at=null where id=? and deleted_at is not null",
                      (1,)).rowcount == 0
    assert db.execute("select count(*) from scadenze").fetchone()[0] == 2
with sqlite3.connect(":memory:") as new_db:
    new_db.execute(sql)
    assert 'deleted_at' in [x[1] for x in new_db.execute("pragma table_info(scadenze)")]
print("OK: schema nuovo, migrazione v7, spostamento, filtro, ripristino, idempotenza, campi preservati")
