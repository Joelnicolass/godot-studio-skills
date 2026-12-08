@tool
extends EditorInspectorPlugin

## Editor only: a HairLocks3D's inspector without the spring-bone settings it makes for each lock.
## They are made again from its numbers each time (not saved, nor edited by hand); the native class
## lists them on its own, where the node's _validate_property does not reach.


func _can_handle(object: Object) -> bool:
	return object is HairLocks3D


func _parse_property(
	_object: Object,
	_type: Variant.Type,
	name: String,
	_hint_type: PropertyHint,
	_hint_string: String,
	_usage_flags: int,
	_wide: bool
) -> bool:
	return name.begins_with("settings/")
