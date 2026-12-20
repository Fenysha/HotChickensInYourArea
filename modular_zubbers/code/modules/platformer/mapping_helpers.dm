/obj/effect/mapping_helpers/atom_injector/element_injector/platformer_floor
	name = "Platformer - floor"
	target_type = /turf
	element_type = /datum/element/platformer_floor

/obj/effect/mapping_helpers/atom_injector/element_injector/platformer_grip
	name = "Platformer - handhold (set target_type)"
	target_type = /obj/structure
	element_type = /datum/element/platformer_grip

/obj/effect/mapping_helpers/atom_injector/element_injector/platformer_ladder
	name = "Platformer - ladder"
	target_type = /turf
	element_type = /datum/element/platformer_ladder

/obj/effect/mapping_helpers/atom_injector/element_injector/platformer_entry
	name = "Platformer - enter"
	target_type = /turf
	element_type = /datum/element/platformer_gate
	/// Set to FALSE to enable the mode without adding a platform to this turf.
	var/platform = TRUE

/obj/effect/mapping_helpers/atom_injector/element_injector/platformer_entry/inject(atom/target)
	if(platform)
		return ..()
	target.AddElement(/datum/element/platformer_gate/no_platform)

/obj/effect/mapping_helpers/atom_injector/element_injector/platformer_entry/no_platform
	name = "Platformer - enter without platform"
	platform = FALSE

/obj/effect/mapping_helpers/atom_injector/element_injector/platformer_platform
	name = "Platformer - pass-through platform"
	target_type = /turf/open
	element_type = /datum/element/platformer_platform

/obj/effect/mapping_helpers/atom_injector/element_injector/platformer_platform/grippable
	name = "Platformer - grippable pass-through platform"
	element_type = /datum/element/platformer_platform/grippable

/obj/effect/mapping_helpers/atom_injector/element_injector/platformer_exit
	name = "Platformer - exit"
	target_type = /turf
	element_type = /datum/element/platformer_gate/exit
