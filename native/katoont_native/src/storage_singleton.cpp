// SPDX-License-Identifier: MIT
#include "storage_singleton.h"

#include <godot_cpp/core/class_db.hpp>

using namespace godot;

namespace katoont {

void KaToonTStorage::_bind_methods() {
	ClassDB::bind_method(D_METHOD("exclude_from_backup", "path"), &KaToonTStorage::exclude_from_backup);
	ClassDB::bind_method(D_METHOD("is_excluded_from_backup", "path"), &KaToonTStorage::is_excluded_from_backup);
}

bool KaToonTStorage::exclude_from_backup(const String &path) {
	return platform_exclude_from_backup(path.utf8().get_data());
}

bool KaToonTStorage::is_excluded_from_backup(const String &path) {
	return platform_is_excluded_from_backup(path.utf8().get_data());
}

} // namespace katoont
