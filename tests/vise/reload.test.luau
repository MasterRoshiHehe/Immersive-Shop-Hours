local T = require("vise_test")
T.test("reloads", function() T.reload("immersive_shop_hours") T.wait(3000) T.truthy(T.log_count("immersive_shop_hours:") >= 2) end)
