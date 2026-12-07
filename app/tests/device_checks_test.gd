extends GdUnitTestSuite
## The device checks panel (G04, G07): builds, labels, and reports honestly on desktop.


func _panel() -> DeviceChecks:
	var proof: AssemblyProof = auto_free(AssemblyProof.new())
	add_child(proof)
	var p: DeviceChecks = auto_free(DeviceChecks.new())
	p.proof = proof
	add_child(p)
	return p


func test_buttons_are_named_for_screen_readers() -> void:
	var p := _panel()
	assert_array(A11y.audit(p)).is_empty()


func test_desktop_has_no_phone_encoder_so_export_is_not_g04_proof() -> void:
	# The panel reports "NOT the phone encoder" whenever the sink is not native.
	if not MovieSink.native_available():
		assert_bool(MovieExport.make_sink() is NativeMp4Sink).is_false()
