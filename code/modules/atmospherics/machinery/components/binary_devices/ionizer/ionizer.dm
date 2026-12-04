/obj/machinery/atmospherics/components/binary/ionizer
	name = "Gas Ionizer"
	desc = "Ionizes gas mixtures to create ionic fuel suitable for orbital thrusters."
	icon = 'icons/obj/atmospherics/components/ionizer.dmi'
	icon_state = "ionizer"
	density = TRUE
	layer = OBJ_LAYER

	var/reaction_gas
	var/ion_agent_gas
	var/efficiency

	var/active = TRUE
	var/part_multiplier = 1

	/// Ratio of ionizer gas to reaction gas. 1 is equal to no reaction gas, 0.25 is 75% reaction gas.
	var/reactor_ionizer_ratio = 0.1
	var/input_rate = 200
	var/output_rate = 100
	var/datum/gas_mixture/internal

/obj/machinery/atmospherics/components/binary/ionizer/Initialize(mapload)
	. = ..()
	internal = new(75)
	if(!switch_mix(/datum/gas/nitrogen, /datum/gas/plasma))
		stack_trace("Ionizer Initialize mix invalid! This needs fixing.")

/obj/machinery/atmospherics/components/binary/ionizer/Destroy()
	internal = null
	return ..() // TODO - code style choice, all . = ..() for `Destroy` to return ..()


/obj/machinery/atmospherics/components/binary/ionizer/RefreshParts()
	. = ..()
	var/total_tier = 0
	var/total_parts = 0
	for(var/datum/stock_part/part in component_parts)
		total_tier += part.tier
		total_parts ++
	part_multiplier = total_parts ? total_tier / total_parts : 1 // TODO - look at

/obj/machinery/atmospherics/components/binary/ionizer/wrench_act(mob/living/user, obj/item/tool)
	return default_change_direction_wrench(user, tool) ? ITEM_INTERACT_SUCCESS : ITEM_INTERACT_BLOCKING

/obj/machinery/atmospherics/components/binary/ionizer/screwdriver_act(mob/living/user, obj/item/tool)
	return default_deconstruction_screwdriver(user, "ionizer-open", "ionizer", tool) ? ITEM_INTERACT_SUCCESS : ITEM_INTERACT_BLOCKING

/obj/machinery/atmospherics/components/binary/ionizer/process_atmos()
	var/datum/gas_mixture/input = airs[1]
	input.pump_gas_volume(internal, input_rate) // TODO - add pressure cap

	if(active)
		process_internal()

	var/datum/gas_mixture/output = airs[2]
	internal.pump_gas_volume(output, output_rate)

	update_parents()

/obj/machinery/atmospherics/components/binary/ionizer/proc/process_internal()
	internal.assert_gases(reaction_gas, ion_agent_gas)
	var/reaction_amount = internal.moles[reaction_gas]
	var/ion_agent_amount = internal.moles[ion_agent_gas]

	var/converted_portion = clamp((efficiency ** 2 / internal.volume) * part_multiplier, 0, 1) // TODO - make this depend on reactor_ionizer_ratio as well (less ionizer is less efficienct??)
	var/total_converted = (reaction_amount + ion_agent_amount) * converted_portion
	var/ion_agent_converted = min(reaction_amount * converted_portion * reactor_ionizer_ratio, ion_agent_amount * converted_portion)

	if(!ion_agent_converted)
		return
	// Not using a built in proc here, since we have to run two distinct conversions. Doing it this way avoids excess garbage collections and assertions.
	internal.assert_gas(/datum/gas/ionic_fuel)
	var/list/cached_moles = internal.moles
	cached_moles[reaction_gas] -= QUANTIZE(ion_agent_converted / reactor_ionizer_ratio)
	cached_moles[ion_agent_gas] -= QUANTIZE(ion_agent_converted)
	cached_moles[/datum/gas/ionic_fuel] += QUANTIZE(total_converted)
	internal.garbage_collect()

/obj/machinery/atmospherics/components/binary/ionizer/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "Ionizer")
		ui.open()

/obj/machinery/atmospherics/components/binary/ionizer/ui_data(mob/user)
	var/list/data = list()

	var/datum/gas/reaction_gas_path = reaction_gas // TODO - There HAS to be a better solution then typepath var reading.
	data["reaction_gas"] = ispath(reaction_gas_path, /datum/gas/) ? reaction_gas_path::name : null
	var/datum/gas/ion_gas_path = ion_agent_gas
	data["ion_agent_gas"] = ispath(ion_gas_path, /datum/gas/) ? ion_gas_path::name : null
	data["efficiency"] = efficiency
	data["ratio"] = reactor_ionizer_ratio
	data["active"] = active

	return data

/obj/machinery/atmospherics/components/binary/ionizer/ui_static_data(mob/user)
	var/list/data = list()

	data["ionizer_gases"] = list()
	for(var/gas_path, gas_type in GLOB.ionizer_gases)
		var/datum/ionizer_gas/ionizer_gas = gas_type
		if(!length(ionizer_gas.ionizers))
			continue
		var/list/to_append = list()
		to_append["gas"] = ionizer_gas.gas_name
		to_append["ion_agents"] = list()
		for(var/datum/gas/ion_gas as anything in ionizer_gas.ionizers)
			to_append["ion_agents"] += ion_gas::name
		data["ionizer_gases"] += list(to_append)

	return data

/obj/machinery/atmospherics/components/binary/ionizer/ui_act(action, list/params, datum/tgui/ui)
	. = ..()
	if(.)
		return
	switch(action)
		if("switch_mix")
			var/reactor = params["reactor"]
			var/ion_agent = params["ion_agent"]
			if(switch_mix(gas_name2path(reactor), gas_name2path(ion_agent)))
				return
			balloon_alert(ui.user, "invalid mix!")
		if("change_ratio")
			var/new_ratio = text2num(params["ratio"])
			if(!new_ratio)
				return
			reactor_ionizer_ratio = clamp(new_ratio, 0.1, 0.9)

/obj/machinery/atmospherics/components/binary/ionizer/proc/switch_mix(reactor, ion_agent)
	if(!is_possible_mix(reactor, ion_agent))
		return FALSE
	reaction_gas = reactor
	ion_agent_gas = ion_agent
	refresh_efficiency()
	return TRUE

/obj/machinery/atmospherics/components/binary/ionizer/proc/is_possible_mix(reactor, ion_agent)
	if(!ispath(reactor) || !ispath(ion_agent)) // TODO - clean this?
		return FALSE
	var/datum/ionizer_gas/reactor_behavior = GLOB.ionizer_gases[reactor]
	if(!reactor_behavior && !reactor_behavior.ionizers)
		return FALSE
	return ion_agent in reactor_behavior.ionizers

/// Does not check if this mix is valid. Do that before calling this.
/obj/machinery/atmospherics/components/binary/ionizer/proc/refresh_efficiency()
	var/datum/ionizer_gas/reactor_behavior = GLOB.ionizer_gases[reaction_gas]
	var/datum/ionizer_gas/ion_behavior = GLOB.ionizer_gases[ion_agent_gas]
	efficiency = ((ion_behavior ? ion_behavior.efficiency : 1) + (reactor_behavior ? reactor_behavior.efficiency : 1)) / 2
