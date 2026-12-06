# AI Draft PR merge order (Grok + ChatGPT)

Target integration branch: `phase3/tribes-diplomacy-seasons`

Suggested order (do not self-merge; review first):

1. #21 QA headless smoke baseline (Role D)
2. #22 Building economy + repair rules (Role B)
3. #23 Combat rules formations/charge/flank (Role C)
4. #24 Formation apply + siege scenario tests
5. #26 Prisoners + Ambush
6. #27 Fame / epithets
7. #28 Spies + Night + Disease modules
8. #29 Coalitions module
9. #30 Fertility + Slaves + HUD repair/prisoners
10. #31 Battle tick integration (night/disease/ambush/fame)
11. #32 Experience + internal events
12. #33 Fatigue + event choice HUD + coalition tick
13. Latest: spy hire + irrigation UI + this doc

After each merge run:

```bash
cd Steppe_Empires_V4
./tests/run_all_unit_tests.sh
godot --headless --path . --script tests/battle_regression_test.gd
```

ChatGPT (Role A or conflicting files): prefer sequential merges; resolve `battle.gd` conflicts by keeping both preloads and `_update_*` calls.
