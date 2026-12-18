class_name Groups

# ONE source for every node-group name in the project (the audit's P2): a raw
# string at a call site fails SILENTLY when it drifts (a typo'd group simply
# matches nothing); a constant is compile-checked everywhere. Groups stay the
# service-lookup channel on purpose — signals are for events flowing to
# unknown listeners, groups are fine for "find me the X" lookups (see the
# audit's signals-vs-groups guidance in notes/BIG problems.md).

const PLAYER := "tower_player"                    # the knight (scripts/player.gd)
const GAME_MANAGER := "game_manager"        # coins find it across scene boundaries
const LEVEL_GENERATOR := "level_generator"  # the tower; also the save-restore reach-through
const SHOP := "shop_spawn"                   # shop nodes found by ShopController
const RELIC_RUNNER := "relic_runner"         # the run-scoped relic engine (relic_pickup finds it)
