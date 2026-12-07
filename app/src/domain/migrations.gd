class_name Migrations
extends RefCounted
## Schema migrations. Each step upgrades a dictionary from version N to N+1 and
## is tested against a synthetic fixture in fixtures/projects/. Version 1 is
## the first schema, so there is nothing to migrate yet; the loop is the seam.


static func migrate(d: Dictionary, from_version: int) -> Dictionary:
	var out := d.duplicate(true)
	var version := from_version
	while version < Project.SCHEMA_VERSION:
		match version:
			_:
				push_error("no migration from schema %d" % version)
				break
		version += 1
	return out
