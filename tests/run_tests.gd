extends SceneTree

var failures: PackedStringArray = []
var passed := 0


func _initialize() -> void:
	_run()
	print("Passed: %d" % passed)
	if failures.is_empty():
		print("TESTS_OK")
		quit(0)
	else:
		for failure in failures:
			print("TEST_FAIL: ", failure)
		quit(1)


func _run() -> void:
	_test_population_conservation()
	_test_construction_cancel_demolish()
	_test_worker_assignment_and_transfer()
	_test_independent_duplicate_buildings()
	_test_caravan_trader_transfer_and_delivery()
	_test_clock_pause_and_speed()
	_test_save_load_round_trip()


func _test_population_conservation() -> void:
	var campaign := CampaignState.create_prototype()
	var village := campaign.settlement(&"mountain_village")
	_expect(village.population == 35, "mountain village starts with 35 civilians")
	_expect(village.available_population() == 35, "all starting civilians are free")
	_expect(campaign.begin_construction(&"mountain_village", 0, &"iron_mine"), "mine construction starts")
	_expect(village.population == 35, "construction does not spend total population")
	_expect(village.available_population() == 33, "construction reserves two workers")
	campaign.advance(8.0)
	_expect(village.slot_building(0) != null, "mine completes")
	_expect(village.available_population() == 35, "builders return after construction")
	_expect(campaign.assign_worker(&"mountain_village", 0), "assign a miner")
	_expect(village.population == 35, "staffing does not spend total population")
	_expect(village.available_population() == 34, "assigned miner leaves free population")
	_expect(campaign.raise_militia(&"mountain_village"), "raise militia")
	_expect(village.population == 30, "militia converts five civilians")
	_expect(village.available_population() == 29, "militia uses free population after staffing")


func _test_construction_cancel_demolish() -> void:
	var campaign := CampaignState.create_prototype()
	var village := campaign.settlement(&"mountain_village")
	_expect(campaign.begin_construction(&"mountain_village", 0, &"iron_mine"), "construction starts")
	campaign.advance(3.0)
	_expect(village.slots[0].project != null, "construction is in progress")
	_expect(campaign.cancel_construction(&"mountain_village", 0), "construction cancels")
	_expect(village.slots[0].is_empty(), "canceled slot is empty")
	_expect(village.available_population() == 35, "cancel returns builders")

	_expect(campaign.begin_construction(&"mountain_village", 0, &"iron_mine"), "mine starts again")
	campaign.advance(8.0)
	_expect(campaign.assign_worker(&"mountain_village", 0), "staff completed mine")
	_expect(campaign.demolish_building(&"mountain_village", 0), "mine demolishes")
	_expect(village.slots[0].is_empty(), "demolished slot is empty")
	_expect(village.available_population() == 35, "demolish returns workers")

	var town := campaign.settlement(&"ironworks_town")
	_expect(campaign.begin_construction(&"ironworks_town", 0, &"smelter"), "smelter starts")
	campaign.advance(8.0)
	town.add_item(&"iron_ore", 5)
	_expect(campaign.assign_worker(&"ironworks_town", 0), "staff smelter")
	campaign.advance(0.1)
	_expect(town.slot_building(0).active_recipe_id == &"smelt_iron", "staffed smelter starts a batch")
	_expect(town.item_count(&"iron_ore") == 0, "smelter consumes ore")
	_expect(campaign.demolish_building(&"ironworks_town", 0), "smelter demolishes mid-batch")
	_expect(town.item_count(&"iron_ore") == 5, "demolish refunds unfinished inputs")


func _test_worker_assignment_and_transfer() -> void:
	var campaign := CampaignState.create_prototype()
	var village := campaign.settlement(&"mountain_village")
	_finish_building(campaign, &"mountain_village", 0, &"iron_mine")
	_finish_building(campaign, &"mountain_village", 1, &"barracks")
	_expect(campaign.assign_worker(&"mountain_village", 0), "assign mine worker")
	_expect(campaign.assign_worker(&"mountain_village", 0), "assign second mine worker")
	_expect(village.slot_building(0).assigned_workers == 2, "mine holds two workers")
	_expect(campaign.remove_worker(&"mountain_village", 0), "remove one mine worker")
	_expect(campaign.assign_worker(&"mountain_village", 1), "reassign worker to barracks")
	_expect(village.slot_building(0).assigned_workers == 1, "mine crew shrinks")
	_expect(village.slot_building(1).assigned_workers == 1, "barracks receives transferred worker")
	_expect(village.available_population() == 33, "two assigned workers remain out of the free pool")
	_expect(village.population == 35, "transfer conserves total population")


func _test_independent_duplicate_buildings() -> void:
	var campaign := CampaignState.create_prototype()
	var village := campaign.settlement(&"mountain_village")
	_finish_building(campaign, &"mountain_village", 0, &"iron_mine")
	_finish_building(campaign, &"mountain_village", 1, &"iron_mine")
	_expect(campaign.assign_worker(&"mountain_village", 0), "staff first mine")
	_expect(campaign.assign_worker(&"mountain_village", 0), "staff first mine again")
	_expect(campaign.assign_worker(&"mountain_village", 1), "staff second mine")
	campaign.advance(4.0)
	_expect(village.item_count(&"iron_ore") == 3, "each mine produces from its own crew")
	_expect(village.slot_building(0).assigned_workers == 2, "first mine keeps two workers")
	_expect(village.slot_building(1).assigned_workers == 1, "second mine keeps one worker")

	var town := campaign.settlement(&"ironworks_town")
	_finish_building(campaign, &"ironworks_town", 0, &"barracks")
	_finish_building(campaign, &"ironworks_town", 1, &"barracks")
	_expect(campaign.raise_militia(&"ironworks_town"), "raise first militia")
	_expect(campaign.raise_militia(&"ironworks_town"), "raise second militia")
	town.add_item(&"iron_kit", 2)
	_expect(campaign.assign_worker(&"ironworks_town", 0), "staff first barracks")
	_expect(campaign.assign_worker(&"ironworks_town", 1), "staff second barracks")
	_expect(campaign.start_soldier_training(&"ironworks_town", 0), "first barracks trains")
	_expect(campaign.start_soldier_training(&"ironworks_town", 1), "second barracks trains independently")
	campaign.advance(6.0)
	_expect(town.soldiers == 2, "both barracks finish their own training")


func _test_caravan_trader_transfer_and_delivery() -> void:
	var campaign := CampaignState.create_prototype()
	var village := campaign.settlement(&"mountain_village")
	var town := campaign.settlement(&"ironworks_town")
	village.add_item(&"iron_ore", 5)
	var origin_pop := village.population
	var dest_pop := town.population
	var caravan := campaign.deploy_caravan(&"mountain_village", &"ironworks_town", &"iron_ore", 5)
	_expect(caravan != null, "caravan deploys with a free trader")
	_expect(village.traders_away == 1, "trader is away after dispatch")
	_expect(village.population == origin_pop, "origin keeps the trader in total population while away")
	_expect(village.item_count(&"iron_ore") == 0, "cargo leaves origin immediately")
	campaign.advance(6.0)
	_expect(village.population == origin_pop - 1, "trader leaves origin on arrival")
	_expect(town.population == dest_pop + 1, "trader joins destination")
	_expect(village.traders_away == 0, "origin no longer counts the trader as away")
	_expect(town.item_count(&"iron_ore") == 5, "caravan delivers cargo")
	_expect(town.available_caravan_ids.has(caravan.id), "empty caravan stays at destination")

	village.population = 0
	village.add_item(&"iron_ore", 5)
	_expect(
		campaign.deploy_caravan(&"mountain_village", &"ironworks_town", &"iron_ore", 5) == null,
		"no caravan without a free trader"
	)


func _test_clock_pause_and_speed() -> void:
	var campaign := CampaignState.create_prototype()
	var village := campaign.settlement(&"mountain_village")
	_finish_building(campaign, &"mountain_village", 0, &"iron_mine")
	_expect(campaign.assign_worker(&"mountain_village", 0), "staff mine for clock test")
	var elapsed_before_pause := campaign.clock.elapsed_seconds
	campaign.set_paused(true)
	campaign.advance(4.0)
	_expect(village.item_count(&"iron_ore") == 0, "paused clock does not produce ore")
	_expect(is_equal_approx(campaign.clock.elapsed_seconds, elapsed_before_pause), "paused clock does not advance time")
	campaign.set_paused(false)
	campaign.set_speed(2.0)
	campaign.advance(2.0)
	_expect(village.item_count(&"iron_ore") == 1, "2x speed produces one ore after 2 real seconds")
	_expect(is_equal_approx(campaign.clock.elapsed_seconds, elapsed_before_pause + 4.0), "2x speed advances four simulation seconds")
	_expect(campaign.clock.day() == 1, "calendar starts on day 1")
	campaign.clock.elapsed_seconds = 0.0
	campaign.advance(30.0)
	_expect(campaign.clock.day() == 2, "calendar advances after 60 simulation seconds")


func _test_save_load_round_trip() -> void:
	var campaign := CampaignState.create_prototype()
	_finish_building(campaign, &"mountain_village", 0, &"iron_mine")
	_expect(campaign.assign_worker(&"mountain_village", 0), "staff mine before save")
	campaign.advance(1.5)
	_expect(campaign.begin_construction(&"mountain_village", 1, &"barracks"), "start barracks construction")
	campaign.advance(2.0)
	var village := campaign.settlement(&"mountain_village")
	village.add_item(&"iron_ore", 5)
	var caravan := campaign.deploy_caravan(&"mountain_village", &"river_village", &"iron_ore", 5)
	_expect(caravan != null, "deploy caravan before save")
	campaign.advance(1.0)
	campaign.select_settlement(&"river_village")
	campaign.set_speed(2.0)

	var path := "user://test_savegame.json"
	_expect(SaveGame.save_campaign(campaign, path), "save writes JSON")

	var loaded := CampaignState.create_prototype()
	_expect(SaveGame.load_campaign(loaded, path), "load reads JSON")
	var loaded_village := loaded.settlement(&"mountain_village")
	_expect(loaded_village.slot_building(0) != null, "loaded mine is present")
	_expect(loaded_village.slot_building(0).assigned_workers == 1, "loaded mine keeps its worker")
	_expect(loaded_village.slots[1].project != null, "loaded construction remains in progress")
	_expect(loaded_village.slots[1].project.building_id == &"barracks", "loaded project keeps building id")
	_expect(loaded_village.traders_away == 1, "loaded origin still has a trader away")
	_expect(loaded.caravans.has(caravan.id), "loaded campaign keeps the caravan id")
	var loaded_caravan := loaded.caravans[caravan.id] as CaravanState
	_expect(loaded_caravan.is_in_transit, "loaded caravan is still in transit")
	_expect(loaded_caravan.cargo_quantity == 5, "loaded caravan keeps cargo")
	_expect(loaded_caravan.trader_count == 1, "loaded caravan keeps its trader")
	_expect(loaded.selected_settlement_id == &"river_village", "loaded selection is restored")
	_expect(is_equal_approx(loaded.clock.speed, 2.0), "loaded clock speed is restored")
	loaded.advance(5.0)
	_expect(loaded.settlement(&"river_village").item_count(&"iron_ore") == 5, "loaded caravan still delivers after remaining travel")
	_expect(loaded.settlement(&"river_village").population == 36, "loaded trader still transfers on arrival")


func _finish_building(campaign: CampaignState, settlement_id: StringName, slot_index: int, building_id: StringName) -> void:
	_expect(campaign.begin_construction(settlement_id, slot_index, building_id), "start %s" % String(building_id))
	campaign.advance(8.0)
	_expect(campaign.settlement(settlement_id).slot_building(slot_index) != null, "complete %s" % String(building_id))


func _expect(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failures.append(message)
