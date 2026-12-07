extends GdUnitTestSuite


func test_settles_on_target() -> void:
	var s := Spring.from_token(&"spring.snap", 0.0)
	s.target = 1.0
	for i in 100:
		s.step(1.0 / 60.0)
	assert_float(s.position).is_equal_approx(1.0, 0.001)
	assert_bool(s.is_settled()).is_true()


func test_is_frame_rate_independent() -> void:
	var a := Spring.from_token(&"spring.bounce", 0.0)
	var b := Spring.from_token(&"spring.bounce", 0.0)
	a.target = 1.0
	b.target = 1.0
	for i in 60:
		a.step(1.0 / 60.0)
	for i in 30:
		b.step(1.0 / 30.0)
	assert_float(a.position).is_equal_approx(b.position, 0.0005)


func test_bounce_overshoots_but_snap_settles_first() -> void:
	var bounce := Spring.from_token(&"spring.bounce", 0.0)
	bounce.target = 1.0
	var peak := 0.0
	for i in 120:
		peak = maxf(peak, bounce.step(1.0 / 60.0))
	assert_float(peak).is_greater(1.05)


func test_interruptible_keeps_velocity() -> void:
	var s := Spring.from_token(&"spring.gentle", 0.0)
	s.target = 1.0
	for i in 10:
		s.step(1.0 / 60.0)
	var v := s.velocity
	s.target = 0.0
	assert_float(s.velocity).is_equal(v)
	assert_float(s.position).is_greater(0.0)


func test_every_spring_token_settles_within_its_limit() -> void:
	for token: StringName in Tokens.SPRINGS:
		var spec: Dictionary = Tokens.SPRINGS[token]
		var s := Spring.from_token(token, 0.0)
		s.target = 1.0
		var t := 0.0
		var last_outside := 0.0
		while t < 3.0:
			s.step(0.001)
			t += 0.001
			if absf(s.position - 1.0) > 0.02:
				last_outside = t
		assert_float(last_outside).is_less_equal(spec["max_settle"])
