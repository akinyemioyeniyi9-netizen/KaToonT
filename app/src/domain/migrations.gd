class_name Migrations
extends RefCounted
## Schema migrations. Each step upgrades a dictionary from version N to N+1 and
## is tested against a synthetic fixture in fixtures/projects/. Schema 2 (PR-13) adds
## the shape board, empty for older projects.


static func migrate(d: Dictionary, from_version: int) -> Dictionary:
	var out := d.duplicate(true)
	var version := from_version
	while version < Project.SCHEMA_VERSION:
		match version:
			1:
				out["shapes"] = []  # schema 2 adds the shape board
			2:
				out["objects"] = []  # schema 3 adds the object library
			_:
				push_error("no migration from schema %d" % version)
				break
		version += 1
	return out
