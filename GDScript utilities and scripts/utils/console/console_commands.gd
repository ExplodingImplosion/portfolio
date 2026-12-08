const BBCode = Console.BBCode
const Profiler = preload("res://utilities/profiler.gd")
#region Generic helper functions
static func get_root() -> Window:
	return (Engine.get_main_loop() as SceneTree).get_root()
static func get_tree() -> SceneTree:
	return (Engine.get_main_loop() as SceneTree)
# based on https://www.reddit.com/r/godot/comments/l8ximk/comment/iuh97y0/ (https://web.archive.org/web/20221031115507/https://www.reddit.com/r/godot/comments/l8ximk/comment/iuh97y0/)
static func to_binary_string(num: int, Ob: bool = false, min_size: int = 0) -> String:
	var string := ""
	var n : = num
	while n > 0:
		string = str(n&1) + string
		n = n>>1
	assert(string.bin_to_int() == num, "String %s.bin_to_int() number %s != %s."%[string,string.bin_to_int(),num])
	# Why is this not working?
	#string.lpad(min_size,"0")
	if min_size > string.length():
		for i in min_size - string.length():
			string = "0" + string
	if Ob:
		string = "0b" + string
	return string
#endregion

const quit_aliases: PackedStringArray = ["exit","stop"]
const quit_help = "Quits the game. " + help_help
static func quit_cmd() -> void:
	get_tree().quit()

const max_fps_help = "Sets the maximum FPS of the game using Engine.set_max_fps."
static func max_fps_cmd(fps: int = -1) -> void:
	if fps == -1:
		Console.cwrite("Current max FPS:",Engine.get_max_fps())
		return
	elif fps == -2:
		fps = roundi(DisplayServer.screen_get_refresh_rate())
	Engine.set_max_fps(fps)
	Console.cwrite("Max FPS set to:",Engine.get_max_fps())

const res_help = "Sets the resolution of the game."
static func res_cmd(resx: int, resy: int) -> void:
	get_root().set_size(Vector2i(resx,resy))

const vsync_aliases: PackedStringArray = ["v_sync","set_v_sync","get_v_sync"]
const vsync_help = "If a valid argument is included, sets vsync to the desired value. Otherwise, returns the current vsync value."
static func vsync_cmd(mode: int = -1) -> void:
	var real_mode := clampi(mode,DisplayServer.VSYNC_DISABLED,DisplayServer.VSYNC_MAILBOX)
	if mode == real_mode:
		Console.write("Setting vsync to %s."%["on" if mode else "off"])
		DisplayServer.window_set_vsync_mode(mode)
	else:
		
		Console.write("Vsync is %s."%("on" if DisplayServer.window_get_vsync_mode() else "off"))

#const change_scene_help = "Changes the current scene to a given filepath."
#static func change_scene_cmd(scene_path: String) -> void:
	#get_tree().change_scene_to_file(scene_path)

const fullscreen_help = "Turns fullscreen on, or turns it off if the argument false is passed."
static func fullscreen_cmd(onoff := true) -> void:
	if onoff:
		if not OS.has_feature("editor"):
			get_root().mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		else:
			get_root().mode = Window.MODE_FULLSCREEN
	else:
		get_root().mode = Window.MODE_WINDOWED

static func toggle_fullscreen_cmd() -> void:
	fullscreen_cmd(get_root().mode == Window.MODE_WINDOWED)

const windowed_help = "Forces the game into windowed mode."
static func windowed_cmd() -> void:
	fullscreen_cmd(false)

# maybe only make this work if its a debug build
const change_setting_help = "Changes the supplied setting path to the supplied new value. Only works if the new value is the same type as the previous value. Does NOT update setting variables used by scripts. (i.e. For most custom settings, a restart is required before changes take effect)."
const change_setting_aliases: PackedStringArray = ["set_setting"]
const change_setting_debug_only = true
static func change_setting_cmd(setting: String, newvalue: Variant) -> void:
	if !ProjectSettings.has_setting(setting):
		return Console.writerr("Setting %s does not exist."%setting)
	var value: Variant = ProjectSettings.get_setting(setting)
	var value_type := typeof(value)
	var newvalue_type := typeof(newvalue)
	if value_type != newvalue_type:
		return Console.writerr("Setting %s's value %s's type %s is not the same as supplied argument %s's type of %s."%[setting,value,type_string(value_type),newvalue,type_string(newvalue_type)])
	ProjectSettings.set_setting(setting,newvalue)
	Console.write("Changed setting %s to %s."%[setting,newvalue])

const get_setting_help = "Prints the current value of the supplied setting path."
const get_setting_aliases: PackedStringArray = ["print_setting"]
static func get_setting_cmd(setting: String) -> void:
	if ProjectSettings.has_setting(setting):
		return Console.write("%s: %s"%[setting,ProjectSettings.get_setting(setting,null)])
	else:
		return Console.writerr("Setting %s does not exist."%setting)

const get_all_settings_advanced_aliases: PackedStringArray = ["get_settings_advanced","get_settings_a"]
const get_all_settings_advanced_help = "Prints every single setting in ProjectSettings and their properties to the console."
static func get_all_settings_advanced_cmd() -> void:
	var properties := ProjectSettings.get_property_list()
	for property in properties:
		if property.name == "ProjectSettings" or property.name == "script":
			continue
		Console.write_in_color(property.name as String,Color.YELLOW)
		for key in property.keys():
			if key != "name":
				if (property[key] is String or property[key] is StringName) and property[key] == "":
					continue
				Console.write(BBCode.set_color(Console.indent_string+str(key)+": ",Color.CYAN)+BBCode.set_color(
					type_string(property[key]) if key == "type" else to_binary_string(property[key],false,29) if key == "usage" or key == "hint" else str(property[key]),Color.GREEN))
				await Console.await_if_out_of_time()
		Console.write(
			BBCode.set_color(Console.indent_string+"value: ",Color.CYAN)+
			BBCode.set_color(str(ProjectSettings.get_setting(property.name)),Color.LIGHT_SALMON)
			)
		await Console.await_if_out_of_time()

const get_all_settings_help = "Prints every single setting in Projectsettings and their values to the console."
static func get_all_settings_cmd() -> void:
	var properties := ProjectSettings.get_property_list()
	for property in properties:
		if property.name == "ProjectSettings" or property.name == "script":
			continue
		write_setting(property.name)
		await Console.await_if_out_of_time()

static func write_setting(setting: String) -> void:
	Console.write(BBCode.set_color(setting as String + ": ",Color.YELLOW)+BBCode.set_color(str(ProjectSettings.get_setting(setting)),Color.LIGHT_SALMON))

const get_settings_aliases: PackedStringArray = ["get_settings_section","check_settings","get_settings_s"]
const get_settings_help = "Prints the settings and their values at the supplied path to the console."
static func get_settings_cmd(section: String = "") -> void:
	if section.is_empty():
		get_all_settings_cmd()
		return
	var properties := ProjectSettings.get_property_list()
	for property in properties:
		if (property.name as String).begins_with(section):
			write_setting(property.name as String)
			await Console.await_if_out_of_time()

const time_scale_aliases: PackedStringArray = ["set_time_scale","change_time_scale", "get_time_scale"]
const time_scale_auth_only = true
const time_scale_help = "Sets the engine's timescale to the supplied value, or prints it to the console if an invalid argument is passed."
static func time_scale_cmd(amnt: float = 0.) -> void:
	if amnt <= 0.:
		Console.write("Engine time scale is %s"%Engine.time_scale)
		return
	Engine.time_scale = amnt

const reset_time_scale_help = "Sets the engine's timescale to 1."
static func reset_time_scale_cmd() -> void:
	time_scale_cmd(1)

const set_max_text_rendering_duration_before_deferrment_help = "Sets the amount of time, in the unit of the fraction of time duration between the last frame completed and when the game wants to finish the next frame by with the game's target FPS, for which how long specific lists can be rendered for in one frame without being deferred."
const set_max_text_rendering_duration_before_deferrment_aliases: PackedStringArray = ["max_text_render_time","max_text_render_frac"]
static func set_max_text_rendering_duration_before_deferrment_cmd(fraction: float) -> void:
	Console.text_max_frame_duration_before_deferrment = fraction
	ProjectSettings.set_setting(Console.CONSOLE_TEXT_MAX_FRAME_DURATION_BEFORE_DEFERRMENT_SETTING_PATH,fraction)

const mem_help_string = "Prints the current and peak static memory usages to the console, in %s"

const print_mem_help = mem_help_string%"bytes."
static func print_mem_cmd() -> void:
	Console.write("Current memory usage: %s\nPeak memory usage: %s"%[String.humanize_size(OS.get_static_memory_usage()),String.humanize_size(OS.get_static_memory_peak_usage())])

const print_mem_verbose_help = mem_help_string%"bytes, megabytes, and gigabytes. Also prints the following:
	- The total amount of usable physical memory on the device, in bytes or -1 if unknown.
	- The amount of free physical memory, that can be immediately allocated without disk access or other costly operation, in bytes or -1 if unknown.
	- The amount of available memory, that can be allocated without extending the swap file(s), in bytes or -1 if unknown.
	- The size of the current thread stack, in bytes or -1 if unknown."
const print_mem_verbose_aliases: PackedStringArray = ["print_mem_verb","print_mem_v"]
static func print_mem_verbose_cmd() -> void:
	print_mem_cmd()
	var meminfo: Dictionary = OS.get_memory_info()
	var value: int
	for key in meminfo:
		value = meminfo[key] as int
		Console.write("%s: %s"%[key,String.humanize_size(value)])

static func inst2dict2array(node: Node) -> Array:
	return inst_to_dict(node).values()

const render_scale_help = "Sets the game's 3D render scale as a factor of 1."
const render_scale_aliases: PackedStringArray = ["set_render_scale","set_renderscale"]
static func render_scale_cmd(scale: float = -1.) -> void:
	if scale == -1.:
		Console.write("Render scale is currently %s."%snappedf(get_root().get_scaling_3d_scale(),.001))
		return
	var root := get_root()
	root.set_scaling_3d_scale(scale)
	apply_render_scale(root.get_scaling_3d_scale())

static func apply_render_scale(scale: float, tree := get_tree()) -> void:
	for node:SubViewport in tree.get_nodes_in_group(&"3DViewport"):
		node.set_scaling_3d_scale(scale)

const upnp_test_aliases: PackedStringArray = ["test_upnp"]
const upnp_test_debug_only = true
const upnp_test_help = "Checks if a UPnP device is available on a worker thread."
static func upnp_test_cmd() -> void:
	Console.write("Starting UPnP test...")
	var task_id := WorkerThreadPool.add_task(upnp_test,false,"UPNP Test")
	var process_frame := get_tree().process_frame
	while not WorkerThreadPool.is_task_completed(task_id):
		await process_frame
	WorkerThreadPool.wait_for_task_completion(task_id)

static func upnp_test() -> void:
	var upnp := UPNP.new()
	upnp.discover()
	var _devices: Array[UPNPDevice] = []
	var _gateway: UPNPDevice = upnp.get_gateway()
	Console.write.call_deferred("UPnP device detected." if upnp.get_device_count() > 0 else "No UPnP device detected.")

static func helpstringhack() -> String:
	return help_string
static var help_string := "
Enter commands by typing a command name. If a command accepts arguments, type arguments using spaces to separate them.\n\nTo show a list of all comands, use the command " + BBCode.set_color("show_commands",Color.CYAN)+".

For information about a specific command, use the command "+BBCode.set_color("help",Color.CYAN)+" with the command you'd like information about as its argument.

For information about all commands, use the command "+BBCode.set_color("help_advanced",Color.CYAN)+".

"
const help_help = "( ͡° ͜ʖ ͡°)"
const help_varadic_reason = "command names"
static func help_cmd(...args) -> void:
	if args.is_empty():
		Console.write(help_string)
	else:
		for arg in args:
			if arg is String:
				specific_command_help(arg)
			else:
				Console.push_warn("%s is a %s, not a valid string."%[arg,type_string(typeof(arg))])

const show_commands_aliases: PackedStringArray = ["show_all_commands","get_commands","commands", "show_c","print_commands","print_c","show_all_c","print_all_c"]
const show_commands_help = "Prints all commands (excluding aliases) to the console."
static func show_commands_cmd() -> void:
	Console.write("All commands:")
	for command in Console.commands:
		Console.write(Console.indent_string+command.get_command_name())
		await Console.await_if_out_of_time()
	Console.write("\nInput help [command] for more details about a specific command. Input help_advanced for more details about all commands.")

static func specific_command_help(command_string: String) -> void:
	
	var command: Console.CommandInfo = Console.get_command(command_string)
	if command == null:
		return Console.write("Command %s does not exist."%[command_string])
	
	# Write command
	Console.write(BBCode.set_color("Command: "+command.get_command_name(),Color.YELLOW))
	
	# Write help string, if it exists.
	if !command.help_string.is_empty():
		Console.write(BBCode.set_color(command.help_string,Color.PINK))
	
	if command.auth_only:
		Console.write(BBCode.set_color("Host only.",Color.INDIAN_RED))
	
	if command.accept_remote:
		Console.write(BBCode.set_color("Callable remotely.",Color.LIGHT_SEA_GREEN))
	
	# Write command arguments
	if command.has_args():
		var num_default_args: int = command.default_args.size()
		if command.num_args:
			Console.write(BBCode.set_color("Arguments:",Color.CHOCOLATE))
			var i: int = 0
			for arg in command.args_info:
				Console.write("%s%s (%s)%s"%[Console.indent_string,arg[0],arg[1]," (Optional)" if command.num_args-num_default_args <= i else "" ])
				i += 1
		if num_default_args:
			Console.write(BBCode.set_color("Optional arguments default values:",Color.CHOCOLATE))
			var arg: Variant
			var le_wrap: String = ""
			for i in num_default_args:
				arg = command.default_args[i]
				if str(arg) == "":
					le_wrap = "\""
				else:
					le_wrap = ""
				Console.write(Console.indent_string+command.args_info[command.num_args-num_default_args+i][0]+" =",le_wrap+BBCode.set_color_by_type(arg)+le_wrap)
		if command.varadic:
			if command.varadic_reason.is_empty():
				Console.write("Takes unlimited %soptional arguments."%("additional " if command.num_args else ""))
			else:
				Console.write("Takes unlimited %s%s as optional arguments."%["additional " if command.num_args else "",command.varadic_reason])
	else:
		Console.write(BBCode.set_color("No arguments.",Color.GREEN*0.9))
	
	# Write aliases
	if command.get_aliases().is_empty():
		Console.write(BBCode.set_color("No aliases.",Color.CYAN))
	else:
		Console.write(BBCode.set_color("Aliases:",Color.CYAN))
		for alias in command.get_aliases():
			Console.write(Console.indent_string+BBCode.set_color(alias,Color.CYAN * 0.7))

static func get_keybind_shortcuts_cmd() -> void:
	for shortcut in Console.shortcuts:
		get_binds_cmd(shortcut)

const help_advanced_help = "Prints advanced help information about all console commands. Equivalent of executing 'help_command' on every console command."
const help_advanced_aliases: PackedStringArray = ["show_commands_advanced","show_aliases","show_commands_and_aliases"]
static func help_advanced_cmd() -> void:
	var command: Console.CommandInfo
	var num_commands: int = Console.commands.size()
	Console.writeln()
	for i in num_commands:
		command = Console.commands[i]
		specific_command_help(command.get_command_name())
		# write 2 newlines until last command
		if i < num_commands - 1:
			Console.writeln()
		await Console.await_if_out_of_time()

const MAIN_MENU_SETTING_PATH = "application/run/main_scene"
static var MAIN_MENU_FILEPATH: String = ProjectSettings.get_setting(MAIN_MENU_SETTING_PATH)
static func main_menu_cmd() -> void:
	assert(!MAIN_MENU_FILEPATH.is_empty(), "nvm i gotta change how i implement MAIN_MENU_FILEPATH cuz its empty rn")
	var tree := get_tree()
	if tree.current_scene.scene_file_path == MAIN_MENU_FILEPATH:
		return Console.write("Already at main menu.")
	Console.write("Returning to main menu.")
	tree.change_scene_to_file(MAIN_MENU_FILEPATH)

const clear_console_help = "Clears all text from the game's embedded console. Does not clear the game's log or console window, and does not clear the console's input history."
const clear_console_aliases: PackedStringArray = ["clear"]
static func clear_console_cmd() -> void:
	Console.readout.clear()

const reset_window_help = "Sets the game's main window to windowed mode, resets its size to default, and centers it on the device's main screen."
static func reset_window_cmd() -> void:
	var root: Window = get_root()
	if root.get_mode() != Window.MODE_WINDOWED:
		root.set_mode(Window.MODE_WINDOWED)
	root.size = root.content_scale_size
	var primary_screen: int = DisplayServer.get_primary_screen()
	root.set_current_screen(primary_screen)
	@warning_ignore("integer_division")
	root.position = DisplayServer.screen_get_size(primary_screen)/2 - root.size/2
	root.size_changed.emit() # maybe call deferred if it's also ever deferred in window utils

const reset_window_soft_help = "Sets the game's main window to windowed mode, resets its size to default, and centers it on its current screen."
static func reset_window_soft_cmd() -> void:
	var root: Window = get_root()
	if root.get_mode() != Window.MODE_WINDOWED:
		root.set_mode(Window.MODE_WINDOWED)
	root.size = root.content_scale_size
	@warning_ignore("integer_division")
	root.position = DisplayServer.screen_get_size(root.get_current_screen())/2 - root.size/2

const tickrate_aliases: PackedStringArray = ["set_tickrate","tickrate","change_physics_simulation_rate","change_tickrate"]
const tickrate_auth_only = true
const tickrate_help = "Sets the engine's physics ticks per second, or prints the current tickrate to the console if an invalid argument is passed."
static func tickrate_cmd(rate: int = 0) -> void:
	if rate <= 0:
		Console.write("Current tickrate: %s"%Engine.physics_ticks_per_second)
		return
	Engine.physics_ticks_per_second = rate

const slow_mo_auth_only = true
const slow_mo_debug_only = true # This is only done because my description of it is bad and it's slightly complicated.
const slow_mo_help = "Unlike time_scale, which maintains the same physics tickrate but multiplies process and physics process delta values by a specified value, this command alters the engine's timescale and tickrate relative to its timescale."
static func slow_mo_cmd(frac: float) -> void:
	@warning_ignore("narrowing_conversion")
	# kinda dumb and overcomplicated to get this as a setting but idk maybe it
	# makes things slightly more intuitive if someone changes the tickrate project
	# setting
	var tickrate := clampi((ProjectSettings.get_setting("physics/common/physics_ticks_per_second",60) as int * frac) as int,1,42069)
	Engine.physics_ticks_per_second = tickrate
	Engine.time_scale = frac
	Console.write("Going %sx slowmo, timescale of %s and tickrate of %s."%[frac,frac,tickrate])

static func write_script_properties(object: Object,exceptions: PackedStringArray = [],prefix: String = "") -> bool:
	for property in object.get_property_list():
		if (property.usage as int) & PROPERTY_USAGE_SCRIPT_VARIABLE and !exceptions.has(property.name):
			Console.colored_desc(prefix+property.name,object[property.name])
			await Console.await_if_out_of_time()
	return true

const reload_console_commands_aliases: PackedStringArray = ["reload_console","refresh_commands","refresh_console"]
const reload_console_commands_debug_only = true
static func reload_console_commands_cmd() -> void:
	Console.reload_commands()
	re_add_shortcuts()
	Console.write("Console commands reloaded.")
const get_all_classes_info_debug_only = true
static func get_all_classes_info_cmd() -> void:
	var global_class_list: Array[Dictionary] = ProjectSettings.get_global_class_list()
	for c in global_class_list:
		Console.write(String(c.class))
		write_script_info(load(c.path))

const get_class_info_debug_only = true
static func get_class_info_cmd(name: String) -> void:
	var global_class_list: Array[Dictionary] = ProjectSettings.get_global_class_list()
	await Console.await_if_out_of_time()
	var script: Script
	for c in global_class_list:
		if c.class == name:
			script = load(c.path)
			break
		await Console.await_if_out_of_time()
	if !script:
		return Console.write("%s not here lmao"%[name])
	
	write_script_info(script)

static func write_script_info(script: Script) -> void:
	var constant_map: Dictionary = script.get_script_constant_map()
	#await Console.await_if_out_of_time()
	Console.write("Constants:")
	for constant in constant_map:
		Console.write(Console.indent_string+"%s: %s"%[constant,str(constant_map[constant])])
		#await Console.await_if_out_of_time()
	Console.writelns(2)
	
	Console.write("Properties:")
	write_array_of_dicts(script.get_script_property_list())
	
	Console.write("Methods:")
	write_array_of_dicts(script.get_script_method_list())
	
	Console.write("Signals:")
	write_array_of_dicts(script.get_script_signal_list())

static func write_array_of_dicts(array: Array[Dictionary]) -> bool:
	for dict in array:
		write_dict_stringkeyonly(dict)
		Console.writeln()
	return true

const hurt_me_auth_only = true
static func hurt_me_cmd(amnt: int, idx := 1) -> void:
	var players := Game.get_service("Players") as Players
	if players:
		if players.local_player:
			idx = clampi(idx-1,0,players.local_player.num_controllers-1)
			var controller := players.local_player.player_controllers[idx]
			if controller.body:
				controller.body.health_component.take_damage(null,amnt)

const kill_me_auth_only = true
const kill_me_aliases: PackedStringArray = ["kill"]
static func kill_me_cmd(idx: int = 1) -> void:
	hurt_me_cmd(42069,idx)

const get_health_auth_only = true
static func get_health_cmd() -> void:
	var nodes := get_tree().get_nodes_in_group(&"health")
	if not nodes.is_empty():
		Console.cwrite(nodes[0].health)

static func write_dict_stringkeyonly(dict: Dictionary) -> void:
	#Console.await_if_out_of_time(await_frac)
	for key in dict:
		Console.write(Console.indent_string+"%s: %s"%[key,str(dict[key])])
		#Console.await_if_out_of_time(await_frac)

const get_classes_debug_only = true
static func get_classes_cmd() -> void:
	var global_class_list: Array[Dictionary] = ProjectSettings.get_global_class_list()
	await Console.await_if_out_of_time()
	for c in global_class_list:
		for property in c:
			Console.write("%s: %s"%[property,c[property]])
			await Console.await_if_out_of_time()
		Console.writeln()

static func register_key_for_action(key: String, action: StringName) -> void:
	var event := InputEventKey.new()
	var keycode := OS.find_keycode_from_string(key)
	if keycode == KEY_NONE:
		return Console.writerr("Invalid key %s."%key)
	event.set_physical_keycode(keycode)
	if InputMap.action_has_event(action,event):
		Console.writerr("Action %s is already bound to button %s."%[action,key])
	else:
		InputMap.action_add_event(action,event)
		save_input_action(action)

static func save_input_action(action: StringName) -> void:
	var setting_path: String = "input/"+action
	var events := InputMap.action_get_events(action)
	var setting: Dictionary = ProjectSettings.get_setting(setting_path,{"deadzone": 0.5, "events": events})
	if setting.events != events:
		setting.events = events
	ProjectSettings.set_setting(setting_path,setting)

static func remove_action(key: String, action: StringName) -> void:
	var event := get_key_event(key)
	if InputMap.action_has_event(action,event):
		remove_action_event(action,event)
	else:
		Console.writerr("Action %s is not bound to button %s."%[action,key])

static func remove_action_event(action: StringName, event: InputEvent) -> void:
	assert(InputMap.action_has_event(action,event), "Action %s must have event %s in order to remove it."%[action,event]) # could be InputMap.event_is_action(event,action)
	InputMap.action_erase_event(action,event)
	save_input_action(action)
	@warning_ignore("static_called_on_instance")
	if Console.command_string_map.has(Console.get_command_key(String(action))):
		if InputMap.action_get_events(action).is_empty():
			InputMap.erase_action(action)
			ProjectSettings.clear("input/"+action)
			Console.shortcuts.erase(action)

static func get_key_event(key: String) -> InputEventKey:
	var event := InputEventKey.new()
	event.set_physical_keycode(OS.find_keycode_from_string(key))
	return event

static func remove_key_from_all_actions(key: String) -> void:
	var event := get_key_event(key)
	var action_unbinded: bool
	for action in InputMap.get_actions():
		if InputMap.event_is_action(event,action):
			Console.write("Unbinding key %s from action %s."%[key,action])
			remove_action_event(action,event)
			action_unbinded = true
	if !action_unbinded:
		Console.writerr("Key %s not bound to any actions."%key)

@warning_ignore_start("static_called_on_instance")
const bind_help = "Binds the supplied button to the supplied action, if it exists, OR binds the supplied button to a supplied console command in place of an action. For instance, a regular action bind can be created as follows: 'bind B ui_back' will execute the action 'ui_back' whenever the B key is pressed. A command bind can be created as follows: 'bind Q quit' will execute the command 'quit' whenever the Q key is pressed."
static func bind_cmd(button: String, action: String) -> void:
	var actn := StringName(action)
	if InputMap.has_action(actn):
		Console.write("Binding %s to action %s."%[button,action])
		register_key_for_action(button,action)
	elif Console.command_string_map.has(Console.get_command_key(action.substr(0,action.findn(" ")))):
		Console.write("Binding %s to command %s."%[button,action])
		if !InputMap.has_action(actn):
			Console.write("Adding command shortcut action %s."%action)
			Console.add_shortcut(actn)
		register_key_for_action(button,action)
	else:
		Console.writerr("Action %s does not exist."%action)
@warning_ignore_restore("static_called_on_instance")

const get_actions_help = "Prints every action in the game, including custom command actions."
static func get_actions_cmd() -> void:
	Console.write("All actions:")
	for action in InputMap.get_actions():
		Console.write(action)
		await Console.await_if_out_of_time()
	Console.writeln()

const get_binds_help = "Prints all of the binds of the supplied action, or executes the command 'get_all_binds' if no action is supplied."
static func get_binds_cmd(action: String = "") -> void:
	if action.is_empty():
		get_all_binds_cmd()
		return
	var actn := StringName(action)
	if InputMap.has_action(actn):
		Console.write(BBCode.set_color("Events bound to action %s:"%action,Color.PLUM))
		for event in InputMap.action_get_events(actn):
			Console.write(BBCode.set_color(str(event),Color.CYAN))
			await Console.await_if_out_of_time()
		Console.writeln()
	else:
		Console.writerr("Action %s does not exist."%action)

const get_all_binds_help = "Prints all of the binds of every action."
const get_all_binds_aliases: PackedStringArray = ["all_binds"]
static func get_all_binds_cmd() -> void:
	Console.write("Binds for all actions:")
	for action in InputMap.get_actions():
		Console.write_in_color(action,Color.YELLOW)
		Console.write("Events bound to action %s:"%action)
		for event in InputMap.action_get_events(action):
			Console.write_in_color(Console.indent_string+str(event),Color.CYAN*0.7)
			await Console.await_if_out_of_time()
		Console.writeln()

const get_bound_keys_help = "Prints all physical keycodes bound to actions, and every action that a key is bound to."
const get_bound_keys_aliases: PackedStringArray = ["get_all_bound_keys","bound_keys","get_key_binds","get_keybinds"]
static func get_bound_keys_cmd() -> void:
	Console.write("All bound keys:")
	var key_map: Dictionary[Key,PackedStringArray]
	for action in InputMap.get_actions():
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				if event.physical_keycode == KEY_NONE:
					continue
				if key_map.has(event.physical_keycode):
					key_map[event.physical_keycode].append(action)
				else:
					key_map[event.physical_keycode] = PackedStringArray([action])
	for key in key_map.keys():
		Console.write_in_color("Actions bound to key %s:"%OS.get_keycode_string(key),Color.CYAN)
		for action in key_map[key]:
			Console.write_in_color(Console.indent_string+action,Color.YELLOW*.7)
			await Console.await_if_out_of_time()
		Console.writeln()

const unbind_help = "Unbinds the supplied buton from the supplied action. If no action is supplied, calls unbind_button on the supplied button."
static func unbind_cmd(button: String, action: String) -> void:
	if action.is_empty():
		return unbind_button_cmd(button)
	if InputMap.has_action(action):
		Console.write("Unbinding %s from action %s"%[button,action])
		remove_action(button,StringName(action))
	else:
		Console.writerr("Action %s does not exist."%action)

const unbind_button_help = "Unbinds the supplied button from all actions."
static func unbind_button_cmd(button: String) -> void:
	remove_key_from_all_actions(button)

static func get_args_cmd() -> void:
	Console.write(OS.get_cmdline_args())

static func get_user_args_cmd() -> void:
	Console.write(OS.get_cmdline_user_args())

static func get_all_args_cmd() -> void:
	var args := OS.get_cmdline_args()
	args.append(" ++ ")
	args.append_array(OS.get_cmdline_user_args())
	Console.write(args)

const restart_help = "Restarts the game. If any arguments are supplied, they replace the previous command line arguments the game launched with."
static func restart_cmd(...args) -> void:
	var cmdline_args: PackedStringArray = OS.get_cmdline_args() + dasharray + OS.get_cmdline_user_args() if args.is_empty() else PackedStringArray(args)
	OS.set_restart_on_exit(true,cmdline_args)
	quit_cmd()

const restartv_help = "Restarts the game with the --verbose launch option. If any arguments are supplied, they replace the previous command line arguments the game launched with."
static func restartv_cmd(...args) -> void:
	var cmdline_args: PackedStringArray = OS.get_cmdline_args() + dasharray + OS.get_cmdline_user_args() if args.is_empty() else PackedStringArray(args)
	OS.set_restart_on_exit(true,PackedStringArray(["--verbose"])+cmdline_args)
	quit_cmd()

const dasharray: PackedStringArray = ["--"]

const copy_help = "Copies the console's output to the user's clipboard."
static func copy_cmd() -> void:
	DisplayServer.clipboard_set(Console.get_text())
	Console.write("Console text copied to clipboard.")

static func window_pos_cmd(x: int, y: int) -> void:
	var root := get_root()
	root.initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
	root.position = Vector2i(x,y)

static func console_pos_cmd(x: int = -1, y: int = -1) -> void:
	if x < 0 or y < 0:
		Console.write("Current console position is %s,%s."%[Console.position.x,Console.position.y])
		return
	Console.position = Vector2i(x,y)

const breakpoint_debug_only = true
static func breakpoint_cmd() -> void:
	breakpoint

const accumulate_inputs_aliases: PackedStringArray = ["accumulate_input","use_accumulated_inputs","use_accumulated_input"]
static func accumulate_inputs_cmd(onoff: bool) -> void:
	Input.set_use_accumulated_input(onoff)

const restart_scene_auth_only = true
const restart_scene_debug_only = true
static func restart_scene_cmd() -> void:
	var tree := get_tree()
	var path := tree.current_scene.scene_file_path
	if path.is_empty():
		return Console.writerr("Can't restart scene when current scene does not come from a packed scene file.")
	Console.write("Restarting scene %s..."%path)
	tree.change_scene_to_file(path)

static func alias_cmd(new_alias: String, command: String) -> void:
	@warning_ignore("static_called_on_instance")
	var command_key := Console.get_command_key(command)
	if !Console.command_string_map.has(command_key):
		return Console.writerr("Can't add an alias for nonexistent command %s."%command)
	@warning_ignore("static_called_on_instance")
	var alias_key := Console.get_command_key(new_alias)
	if Console.command_string_map.has(alias_key):
		return Console.writerr("Can't create %s as an alias since it already exists as a command alias for %s."%[new_alias,Console.get_command(alias_key).get_command_name()])
	var command_info := Console.command_string_map[command_key]
	Console.command_string_map[alias_key] = command_info
	command_info.aliases.append(new_alias)

# lmao
static func run_line_cmd(line: String) -> void:
	Console.execute_line(line)

# Not to be confused with Console.shortcuts, which refers to keyboard shortcuts
# to execute commands. lmao.
static var shortcuts: Array[Console.CommandInfo]

const add_shortcut_aliases: PackedStringArray = ["shortcut"]
static func add_shortcut_cmd(new_shortcut: String, ...args) -> void:
	@warning_ignore("static_called_on_instance")
	var shortcut_key := Console.get_command_key(new_shortcut)
	if Console.command_string_map.has(shortcut_key):
		return Console.writerr("Can't create shortcut %s since it already exists as a command alias for %s."%[new_shortcut,Console.command_string_map[shortcut_key].get_command_name()])
	var shortcut := Console.CommandInfo.new(run_line_cmd.bind(" ".join(args)),new_shortcut)
	Console.command_string_map[shortcut_key] = shortcut
	Console.commands.append(shortcut)
	shortcuts.append(shortcut)

static func re_add_shortcuts() -> void:
	for shortcut in shortcuts:
		Console.command_string_map[shortcut.get_command_key()] = shortcut
		Console.commands.append(shortcut)

const clear_shortcut_aliases: PackedStringArray = ["remove_shortcut"]
static func clear_shortcut_cmd(shortcut: String) -> void:
	@warning_ignore("static_called_on_instance")
	var shortcut_key := Console.get_command_key(shortcut)
	if Console.command_string_map.has(shortcut_key):
		var command := Console.command_string_map[shortcut_key]
		if command.callable.get_bound_arguments_count() > 0:
			Console.command_string_map.erase(shortcut_key)
			Console.commands.erase(command)
			shortcuts.erase(command)
			Console.write("Erasing shortcut '%s'."%shortcut)
		else:
			Console.writerr("'%s' is a built-in command, not a shortcut."%shortcut)
	else:
		Console.writerr("Shortcut '%s' does not exist."%shortcut)

const clear_shortcuts_aliases: PackedStringArray = ["remove_shortcuts","clear_all_shortcuts","remove_all_shortcuts"]
static func clear_shortcuts_cmd() -> void:
	for shortcut in shortcuts:
		clear_shortcut_cmd(shortcut.get_command_name())

const get_shortcuts_aliases: PackedStringArray = ["print_shortcuts","get_all_shortcuts","print_all_shortcuts"]
static func get_shortcuts_cmd() -> void:
	for shortcut in shortcuts:
		Console.write("Shortcut: %s\n\tExecutes: %s"%[BBCode.set_color(shortcut.get_command_name(),Color.CYAN),BBCode.set_color(shortcut.callable.get_bound_arguments()[0],Color.YELLOW)])

static var step_by_step_physics: bool = false
static var stepping_manually: bool = false
const do_step_by_step_physics_debug_only = true
static var was_interpolating: bool
static func do_step_by_step_physics_cmd(on:bool) -> void:
	var tree := get_tree()
	if stepping_manually:
		return Console.writerr("Can't toggle step by step while stepping manually")
	elif step_by_step_physics == on:
		return
	step_by_step_physics = on
	tree.paused = on
	if on:
		was_interpolating = tree.physics_interpolation
	if !manual_step_interp:
		if on:
			tree.physics_interpolation = false
		else:
			tree.physics_interpolation = was_interpolating
	elif not on:
		tree.physics_interpolation = was_interpolating

static var manual_step_interp: bool = true
const interp_during_manual_step_debug_only = true
static func interp_during_manual_step_cmd(on: bool) -> void:
	manual_step_interp = on

const step_physics_debug_only = true
static func step_physics_cmd() -> void:
	var tree := get_tree()
	if step_by_step_physics:
		stepping_manually = true
		await tree.physics_frame
		tree.paused = false
		await tree.physics_frame
		tree.paused = true
		stepping_manually = false

const spawn_scene_debug_only = true
const spawn_scene_auth_only = true
static func spawn_scene_cmd(scene_path: String) -> void:
	var scene := load(scene_path)
	if scene:
		if scene is PackedScene:
			get_root().add_child((scene as PackedScene).instantiate())
		else:
			Console.writerr("%s is not a PackedScene, and cannot be instantiated."%scene_path)
	else:
		Console.writerr("%s does not exist."%scene_path)

const get_undocumented_commands_debug_only = true
static func get_undocumented_commands_cmd() -> void:
	for command in Console.commands:
		if command.help_string == "":
			Console.write(command.get_command_name())

const console_force_native_aliases: PackedStringArray = ["force_native_console","native_console","native_console_window","console_native_window","force_native_console_window","force_console_native_window"]
static func console_force_native_cmd(on: bool = true) -> void:
	var was_visible := Console.visible
	if was_visible:
		Console.disable()
	Console.force_native = on
	if was_visible:
		Console.activate()

static func fov_cmd(fov := 0.) -> void:
	if fov >= 1.0 and fov <= 179.:
		get_root().get_camera_3d().set_fov(fov)
	else:
		Console.write("Current horizontal camera FOV: %s."%get_root().get_camera_3d().get_fov())

const controller_test_debug_only = true
const controller_test_aliases: PackedStringArray = ["c_test"]
static func controller_test_cmd() -> void:
	Console.write(Input.get_connected_joypads())
	for i in Input.get_connected_joypads():
		Console.write("id  	",i)
		Console.write('guid	',Input.get_joy_guid(i))
		Console.write('info	',Input.get_joy_info(i))
		Console.write('name	',Input.get_joy_name(i))

const print_tree_debug_only = true
static func print_tree_cmd(pretty: bool = true) -> void:
	Console.write(get_root().get_tree_string_pretty() if pretty else get_root().get_tree_string())

const print_focus_debug_only = true
static func print_focus_cmd() -> void:
	var focus_owner := get_root().gui_get_focus_owner()
	Console.write(focus_owner.get_path() as String if focus_owner else "No node is currently focused")

const physics_interpolation_aliases: PackedStringArray = ["physics_interp","phys_interp","interp","phys_interpolation"]
static func physics_interpolation_cmd(onoff: bool = true) -> void:
	get_tree().set_physics_interpolation_enabled(onoff)
	Console.write("Setting physics interpolation to %s."%onoff)

static func affinity_cmd(affinity: int) -> void:
	if not OS.has_feature("windows"): return Console.writerr("Assigning affinity isn't supported on anything but Windows.")
	affinity = clampi(affinity,1,255)
	#var bruh := []
	var execute := OS.execute(
		"powershell.exe",
		[
			"(Get-Process -Id %s).ProcessorAffinity = %s"%[
				OS.get_process_id(),affinity
			]
		],
		#bruh,true,true
	)
	Console.write("Result code %s."%execute)
	#Console.cwrite(bruh)

static func priority_cmd(priority: String) -> void:
	if not OS.has_feature("windows"): return Console.writerr("Assigning affinity isn't supported on anything but Windows.")
	priority = priority.remove_chars("\"' _").to_lower()
	var realtime := false
	match priority:
		"low":
			priority = "64"
		"belownormal":
			priority = "16384"
		"normal":
			priority = "32"
		"abovenormal":
			priority = "32768"
		"high":
			priority = "128"
		"realtime":
			priority = "256"
			realtime = true
	
	var prio_string := "(Get-Process -Id %s).PriorityClass = %s"%[
				OS.get_process_id(),priority
			]
	#var bruh := []
	var execute := OS.execute(
		"powershell.exe",
		[
			"Start-Process powershell -Verb RunAs '%s'"%prio_string if realtime else prio_string,
		],
		#bruh,true,aunch_arg = true
static func host_cmd() -> void:
	var menu := get_main_menu()
	if menu:
		menu._on_host_pressed()

const play_debug_only = true
static func play_cmd(scene: String = "res://game/game.tscn") -> void:
	var menu := get_main_menu()
	if menu:
		menu.peer.close()
		menu.peer = OfflineMultiplayerPeer.new()
		menu.start_game(scene)

static func get_main_menu() -> Node:
	return get_root().get_node_or_null(^"Main/Menu")

const NetworkDebugger = preload("res://utilities/network_debugger.gd")

#const connect_defer_launch_arg = true
static func connect_cmd(ip: String = "localhost") -> void:
	var menu := get_main_menu()
	if menu:
		menu.ip_address.text = ip
		menu._on_connect_pressed()
	else:
		Console.writerr("Couldn't connect to %s (not currently at the main menu)."%ip)

const connect_debug_debug_only = true
static func connect_debug_cmd(ip: String = "localhost") -> void:
	var menu := get_main_menu()
	if not menu: return
	NetworkDebugger.start_lag_faker(ip)
	var lag_faker := NetworkDebugger.lag_faker
	var err := lag_faker.connect_to_server(ip,7777)
	if err != OK:
		Console.writerr("Connecting to %s:%s got error %s."%[ip,7777,error_string(err)])
	else:
		var peer := ENetMultiplayerPeer.new()
		menu.peer.close()
		menu.peer = peer
		err = lag_faker.connect_enet_peer(peer)
		if err != OK:
			Console.writerr("Connecting to %s:%s got error %s."%[ip,7777,error_string(err)])
		else:
			menu.start_game()

const fake_lag_debug_only = true
static func fake_lag_cmd(amount: float) -> void:
	var lag_faker := NetworkDebugger.lag_faker
	if !lag_faker: return Console.writerr("Lag faker isn't running.")
	
	lag_faker.set_min_latency(int(amount * 1_000.))

const fake_jitter_debug_only = true
static func fake_jitter_cmd(amount: float) -> void:
	var lag_faker := NetworkDebugger.lag_faker
	if !lag_faker: return Console.writerr("Lag faker isn't running.")
	
	lag_faker.set_jitter(int(amount * 1_000.))
	lag_faker.set_jitter_variance(1.)

const fake_loss_debug_only = true
static func fake_loss_cmd(frequency: int) -> void:
	var lag_faker := NetworkDebugger.lag_faker
	if !lag_faker: return Console.writerr("Lag faker isn't running.")
	
	lag_faker.set_loss(frequency)

const fake_lag_client_debug_only = true
static func fake_lag_client_cmd(amount: float) -> void:
	var lag_faker := NetworkDebugger.lag_faker
	if !lag_faker: return Console.writerr("Lag faker isn't running.")
	
	lag_faker.client_params.fake_min_latency_usec = int(amount * 1_000.)

const fake_lag_server_debug_only = true
static func fake_lag_server_cmd(amount: float) -> void:
	var lag_faker := NetworkDebugger.lag_faker
	if !lag_faker: return Console.writerr("Lag faker isn't running.")
	
	lag_faker.server_params.fake_min_latency_usec = int(amount * 1_000.)

const fake_jitter_client_debug_only = true
static func fake_jitter_client_cmd(amount: float) -> void:
	var lag_faker := NetworkDebugger.lag_faker
	if !lag_faker: return Console.writerr("Lag faker isn't running.")
	
	lag_faker.client_params.fake_jitter_usec = int(amount * 1_000.)

const fake_jitter_server_debug_only = true
static func fake_jitter_server_cmd(amount: float) -> void:
	var lag_faker := NetworkDebugger.lag_faker
	if !lag_faker: return Console.writerr("Lag faker isn't running.")
	
	lag_faker.server_params.fake_jitter_usec = int(amount * 1_000.)

const packet_loss_curve_path = "res://Utilities/Packet Loss Sin Curve.tres"

const use_packet_loss_curve_debug_only = true
static func use_packet_loss_curve_cmd() -> void:
	var lag_faker := NetworkDebugger.lag_faker
	if !lag_faker: return Console.writerr("Lag faker isn't running.")
	lag_faker.set_loss_curve(packet_loss_curve_path)

const use_packet_jitter_curve_debug_only = true
static func use_packet_jitter_curve_cmd() -> void:
	var lag_faker := NetworkDebugger.lag_faker
	if !lag_faker: return Console.writerr("Lag faker isn't running.")
	lag_faker.set_jitter_curve(packet_loss_curve_path)

const fake_loss_client_debug_only = true
static func fake_loss_client_cmd(frequency: int) -> void:
	var lag_faker := NetworkDebugger.lag_faker
	if !lag_faker: return Console.writerr("Lag faker isn't running.")
	
	lag_faker.client_params.fake_loss = frequency

const fake_loss_server_debug_only = true
static func fake_loss_server_cmd(frequency: int) -> void:
	var lag_faker := NetworkDebugger.lag_faker
	if !lag_faker: return Console.writerr("Lag faker isn't running.")
	
	lag_faker.server_params.fake_loss = frequency

static func disconnect_cmd() -> void:
	var game := Game.instance
	if game: game.return_to_menu()

# Does nothing, but allows a remote player to print a string to the host's console.
@warning_ignore("unused_parameter")
static func print_msg_cmd(remote_sender_id: int, msg: String) -> void:
	pass

const PerfOverlay = preload("res://utilities/perf_overlay/perf_overlay.tscn")
static var perf_overlay: CanvasLayer

const performance_overlay_aliases: PackedStringArray = ["perf_overlay"]
static func performance_overlay_cmd() -> void:
	if not perf_overlay:
		perf_overlay = (PerfOverlay.instantiate() as CanvasLayer)
		get_root().add_child(perf_overlay)
		update_performance_overlay_viewports_cmd()
	else:
		perf_overlay.queue_free(); perf_overlay = null

const debug_menu_debug_only = true
static func debug_menu_cmd() -> void:
	if not InputMap.has_action(&"cycle_debug_menu"):
		InputMap.add_action(&"cycle_debug_menu")
	var cycle_action := InputEventAction.new()
	cycle_action.action = &"cycle_debug_menu"
	cycle_action.pressed = true
	Input.parse_input_event(cycle_action)

static func add_viewports(node: Node) -> void:
	for child in node.get_children():
		if child is Viewport:
			if not perf_overlay.measured_rids.has(child.get_viewport_rid()):
				Console.cwrite("Adding viewport",child)
				perf_overlay.add_viewport(child)
		if child.get_child_count() > 0:
			add_viewports(child)

const update_performance_overlay_viewports_aliases: PackedStringArray = ["update_perf_overlay_viewports"]
static func update_performance_overlay_viewports_cmd() -> void:
	if perf_overlay:
		for node in perf_overlay.root.get_children():
			add_viewports(node)
	else:
		Console.write("Performance overlay is currently not active.")

const execute_aliases: PackedStringArray = ["exec"]
static func execute_cmd(path: String) -> void:
	var file := FileAccess.get_file_as_string(path)
	var err := FileAccess.get_open_error()
	if err != OK:
		return Console.writerr("Got error %s attempting to open file '%s'."%[error_string(err),path])
	# BUG! Breaks comments.
	file = file.replacen("\n",";")
	@warning_ignore("static_called_on_instance")
	var commands := Console.get_sub_commands(file)
	for command in commands:
		Console.execute_command(command)

static func print_file_cmd(path: String, parse_commands := false) -> void:
	var file := FileAccess.get_file_as_string(path)
	var err := FileAccess.get_open_error()
	if err != OK:
		return Console.writerr("Got error %s attempting to open file '%s'."%[error_string(err),path])
	if parse_commands:
		file = file.replacen("\n",";")
		@warning_ignore("static_called_on_instance")
		var commands := Console.get_sub_commands(file)
		file = ""
		var i := 1
		for command in commands:
			file += BBCode.set_color("[%s] "%i,Color.GREEN)
			var is_cmd := true
			# NOTE this set of lines is dumb as rocks, enclosing each arg in the same
			# color repeatedly and also adding an extra space at the end
			for string in command:
				file += BBCode.set_color(string,Color.CYAN if is_cmd else Color.ORANGE) + " "
				is_cmd = false
			file += "\n"
			i += 1
		Console.write_in_color(file,Color.CYAN)
	else:
		Console.write_in_color(file,Color.YELLOW)

const mouse_sensitivity_aliases: PackedStringArray = ["sens","sensitivity","m_sens","m_sensitivity","mouse_sens"]
static func mouse_sensitivity_cmd(sensitivity := -1.) -> void:
	if sensitivity <= 0.:
		Console.cwrite("Current mouse sensitivity:",InputManager.BASE_MOUSE_SENSITIVITY)
	else:
		InputManager.BASE_MOUSE_SENSITIVITY = sensitivity

const controller_sensitivity_aliases: PackedStringArray = ["c_sens","c_sensitivity","controller_sens"]
static func controller_sensitivity_cmd(sensitivity := -1.) -> void:
	if sensitivity <= 0.:
		Console.cwrite("Current controller sensitivity:",InputManager.BASE_CONTROLLER_SENSITIVITY)
	else:
		InputManager.BASE_CONTROLLER_SENSITIVITY = sensitivity

const spawn_entity_auth_only = true
const spawn_entity_debug_only = true
static func spawn_entity_cmd(static_entity_name: StringName, owner_peer_id := 1, pos_override: bool = false, pos := Vector3.ZERO, rot := Vector3.ZERO) -> void:
	EntitySpawner.spawn_entity_lmao(static_entity_name,owner_peer_id,0,pos_override,pos,rot)

const get_entity_types_debug_only = true
static func get_entity_types_cmd() -> void:
	for string_id in (Game.get_service("Entities") as Entities).entity_registry._string_ids_to_uids:
		Console.cwrite(string_id)

const print_aliases: PackedStringArray = ["write","echo"]
static func print_cmd(...args) -> void:
	for arg in args:
		Console.write(arg)

# Misleading name lmao
const print_rich_aliases: PackedStringArray = ["write_rich","echo_rich"]
static func print_rich_cmd(...args) -> void:
	for arg in args:
		Console.cwrite(arg)

const get_profiled_functions_debug_only = true
static func get_profiled_functions_cmd(physics := true) -> void:
	var tree := get_tree()
	(tree.physics_frame if physics else tree.process_frame).connect(print_profilers,CONNECT_DEFERRED|CONNECT_ONE_SHOT)

static func print_profilers() -> void:
	for profiler:Profiler in Profiler.profilers.values():
		Console.cwrite(profiler)

const get_profiled_functions_verbose_debug_only = true
static func get_profiled_functions_verbose_cmd(physics := true) -> void:
	var tree := get_tree()
	(tree.physics_frame if physics else tree.process_frame).connect(print_profilers_verbose,CONNECT_DEFERRED|CONNECT_ONE_SHOT)

static func print_profilers_verbose() -> void:
	for profiler:Profiler in Profiler.profilers.values():
		Console.cwrite(profiler,profiler.get_times())

const get_profiled_function_debug_only = true
static func get_profiled_function_cmd(function: String, physics := true) -> void:
	var tree := get_tree()
	(tree.physics_frame if physics else tree.process_frame).connect(print_profiled_function.bind(function,false),CONNECT_DEFERRED|CONNECT_ONE_SHOT)

static func print_profiled_function(function: StringName, verbose: bool) -> void:
	if Profiler.profilers.has(function):
		if verbose:
			var profiler := Profiler.profilers[function]
			Console.cwrite(profiler,profiler.get_times())
		else:
			Console.cwrite(Profiler.profilers[function])
	else:
		Console.writerr("Function %s is not being profiled."%function)

const Splitscreen = preload("res://splitscreen/splitscreen.gd")

const get_profiled_function_verbose_debug_only = true
static func get_profiled_function_verbose_cmd(function: String, physics := true) -> void:
	var tree := get_tree()
	(tree.physics_frame if physics else tree.process_frame).connect(print_profiled_function.bind(function,true),CONNECT_DEFERRED|CONNECT_ONE_SHOT)

static var override_random_seed := false
const override_random_seed_debug_only = true
static func override_random_seed_cmd(onoff := true) -> void:
	Console.write("Turning random seed override %s"%("On" if onoff else "Off"))
	override_random_seed = onoff

static var seed_override := 0
const seed_override_debug_only = true
static func seed_override_cmd(override := 0) -> void:
	Console.cwrite("Seed override is now",override)
	seed_override = override

const randomize_seed_override_debug_only = true
static func randomize_seed_override_cmd() -> void:
	seed_override_cmd(randi())

static func noclip_cmd() -> void:
	var game := Game.instance
	if game:
		var players := game.get_node("Players") as Players
		if players:
			var player := players.get_player_by_id(players.multiplayer.get_unique_id())
			if player:
				if player.player_controller:
					if player.player_controller.body:
						player.player_controller.body.mover.noclip = !player.player_controller.body.mover.noclip

const set_num_local_players_aliases: PackedStringArray = ["set_number_of_local_players","num_users","set_num_users","set_number_of_users","local_players"]
static func set_num_local_players_cmd(local_players := 0) -> void:
	if local_players <= 0:
		Console.write("Current number of local players: %s."%Splitscreen.num_local_players)
		return
	Splitscreen.num_local_players = clampi(local_players,1,8)

# Maybe make this a static var? idk it probably doesnt matter. but would this
# bus ever get reordered? who knows lmao
static func get_master_volume_bus_idx() -> int:
	return AudioServer.get_bus_index(&"Master")

const MASTER_VOLUME_SETTING = "audio/general/master_volume"
static func set_volume(volume: float) -> void:
	AudioServer.set_bus_volume_linear(get_master_volume_bus_idx(),volume)
	ProjectSettings.set_setting(MASTER_VOLUME_SETTING,volume)

const set_volume_help = "Sets the game's master volume as a factor of 1."
const set_volume_aliases: PackedStringArray = ["set_volume","master_volume","set_master_volume","get_volume","get_master_volume"]
static func volume_cmd(scale: float = -1.) -> void:
	if scale == -1.:
		Console.write("Volume is currently %s%."%snappedf(100.*ProjectSettings.get_setting(MASTER_VOLUME_SETTING,1.),.001))
		return
	set_volume(scale)

const test_bit_buffer_debug_only = true
static func test_bit_buffer_cmd() -> void:
	var bitbuffer := StreamPeerBitBuffer.allocate(128,1024)
	Console.cwrite("Put 1024 allocated trues")
	for i in 1024:
		bitbuffer.put_bool(true);
	test_export_reimport(bitbuffer)
	Console.cwrite("Put 1024 allocated trues")
	for i in 1024:
		bitbuffer.put_bool(false)
	test_export_reimport(bitbuffer)
	Console.cwrite("Put 1024 unallocated trues and falses")
	bitbuffer.reallocate_bools(1); bitbuffer.bool_position = 1024;
	for i in 1024:
		bitbuffer.put_bool(i % 2 == 0)
	test_export_reimport(bitbuffer)
	Console.cwrite("Put some bullshit")
	var five := Vector3.ONE * 5; var tau := Vector2.ONE * TAU; var pi := Vector2.ONE * PI;
	var half := Vector2.ONE / 2.; var p1 := Vector2.ONE * .1;
	var vp := bitbuffer.get_var_pos()
	bitbuffer.put_v3(five)
	bitbuffer.put_nv2_half(half,1.)
	bitbuffer.put_nv2_half(p1,1.)
	bitbuffer.put_rv2_half(tau)
	bitbuffer.put_rv2_half(pi)
	bitbuffer.seek_var_pos(vp)
	var dfive := bitbuffer.get_v3()
	var dhalf := bitbuffer.get_nv2_half(1.)
	var dp1 := bitbuffer.get_nv2_half(1.)
	var dtau := bitbuffer.get_rv2_half(TAU)
	var dpi := bitbuffer.get_rv2_half(TAU)
	
	Console.get_assertfail_msg(dfive.is_equal_approx(five),"%s != %s"%[dfive,five],true)
	Console.get_assertfail_msg(dhalf.is_equal_approx(half),"%s != %s"%[dhalf,half],true)
	Console.get_assertfail_msg(dp1.is_equal_approx(p1),"%s != %s"%[dp1,p1],true)
	Console.get_assertfail_msg(wrapf(dtau.x,0.,TAU) - wrapf(tau.x,0.,TAU) < .001,"%s != %s"%[wrapf(dtau.x,0.,TAU), wrapf(tau.x,0.,TAU)],true)
	Console.get_assertfail_msg(dpi - pi < Vector2.ONE * .001,"%s != %s"%[dpi,pi],true)
	
	test_export_reimport(bitbuffer)
	
	Console.cwrite("Put more bools and continuously push back variables")
	
	for i in 1024:
		var ap1 := bitbuffer.get_position(); var vp1 := bitbuffer.get_var_pos();
		bitbuffer.put_bool(i % 2 == 0)
		var ap2 := bitbuffer.get_position(); var vp2 := bitbuffer.get_var_pos();
		if i % 8 != 0:
			Console.get_assertfail_msg(ap1 == ap2,"absolute position %s stayed the same as %s on iter %s"%[ap1, ap2,i],true)
		else:
			Console.get_assertfail_msg(ap1 != ap2,"absolute position %s changed to %s on iter %s"%[ap1, ap2,i],true)
		Console.get_assertfail_msg(vp1 == vp2,"byte-aligned position %s changed to %s on iter %s"%[vp1, vp2,i],true)
	
	bitbuffer.seek(bitbuffer.get_size()-1)
	test_export_reimport(bitbuffer)
	
	var dfive2 := bitbuffer.get_v3()
	var dhalf2 := bitbuffer.get_nv2_half(1.)
	var dp12 := bitbuffer.get_nv2_half(1.)
	var dtau2 := bitbuffer.get_rv2_half(TAU)
	var dpi2 := bitbuffer.get_rv2_half(TAU)
	
	Console.get_assertfail_msg(dfive == dfive2, "%s != %s"%[dfive,dfive2],true)
	Console.get_assertfail_msg(dhalf == dhalf2, "%s != %s"%[dhalf,dhalf2],true)
	Console.get_assertfail_msg(dp1 == dp12, "%s != %s"%[dp1,dp12],true)
	Console.get_assertfail_msg(dtau == dtau2, "%s != %s"%[dtau,dtau2],true)
	Console.get_assertfail_msg(dpi == dpi2, "%s != %s"%[dpi,dpi2],true)
	

static func test_export_reimport(bitbuffer: StreamPeerBitBuffer) -> void:
	var bytes := bitbuffer.export();
	Console.cwrite(bitbuffer.get_size(), bitbuffer.bool_position, bitbuffer.bool_bytes, bitbuffer.get_var_pos(), bitbuffer.get_position())
	Console.cwrite(bytes.size()-4)
	bitbuffer.import(bytes)
	Console.cwrite(bitbuffer.get_size(), bitbuffer.bool_position, bitbuffer.bool_bytes, bitbuffer.get_var_pos(), bitbuffer.get_position())
	Console.get_assertfail_msg(bytes.slice(4) == bitbuffer.data_array,"fuck da test failed! exported bytes != reimported bytes",true)