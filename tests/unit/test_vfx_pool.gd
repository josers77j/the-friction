class_name TestVfxPool
extends GdUnitTestSuite


func test_pool_reuses_instances_without_exceeding_max_size() -> void:
	var pool: VfxPool = auto_free(VfxPool.new())
	add_child(pool)

	var created_count: Array[int] = [0]
	pool.configure(func() -> Node3D:
		created_count[0] += 1
		var node := Node3D.new()
		node.name = "Vfx_%d" % created_count[0]
		return node
	, 3)

	var acquired: Array[Node3D] = []
	for i in range(7):
		var inst: Node3D = pool.acquire(Vector3(float(i), 0.0, 0.0))
		assert_object(inst).is_not_null()
		acquired.append(inst)

	assert_int(pool.get_active_count()).is_equal(3)
	assert_int(created_count[0]).is_equal(3)
	assert_object(acquired[3]).is_equal(acquired[0])
	assert_object(acquired[4]).is_equal(acquired[1])
	assert_object(acquired[5]).is_equal(acquired[2])
	assert_object(acquired[6]).is_equal(acquired[0])
