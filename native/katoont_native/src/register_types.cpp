// SPDX-License-Identifier: MIT
#include "media_encoder.h"
#include "storage_singleton.h"

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>

using namespace godot;

static katoont::KaToonTStorage *storage = nullptr;

void katoont_init(ModuleInitializationLevel level) {
	if (level != MODULE_INITIALIZATION_LEVEL_SCENE) {
		return;
	}
	GDREGISTER_CLASS(katoont::KaToonTMedia);
	GDREGISTER_CLASS(katoont::KaToonTStorage);
	storage = memnew(katoont::KaToonTStorage);
	Engine::get_singleton()->register_singleton("KaToonTStorage", storage);
}

void katoont_exit(ModuleInitializationLevel level) {
	if (level != MODULE_INITIALIZATION_LEVEL_SCENE) {
		return;
	}
	Engine::get_singleton()->unregister_singleton("KaToonTStorage");
	memdelete(storage);
	storage = nullptr;
}

extern "C" GDExtensionBool GDE_EXPORT katoont_native_init(GDExtensionInterfaceGetProcAddress get_proc, GDExtensionClassLibraryPtr library, GDExtensionInitialization *init) {
	GDExtensionBinding::InitObject obj(get_proc, library, init);
	obj.register_initializer(katoont_init);
	obj.register_terminator(katoont_exit);
	obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return obj.init();
}
