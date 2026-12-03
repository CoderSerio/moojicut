///|
fn plan_clips(plan : Map[String, Json], key : String) -> Array[Json] {
  match plan.get(key) {
    Some(Array(values)) => values
    _ => abort("missing " + key)
  }
}

///|
fn assert_media_plan_matches(id : Int32) -> Unit raise {
  let state = current(id)
  let doc = object(state["document"])
  let plan = object(state["plan"])
  let source = object(doc["source"])
  let handle = media_plan_open(id)
  assert_true(handle > 0)
  assert_eq(media_plan_value(handle, 0), integer(source, "width", 1, 32768).to_int())
  assert_eq(media_plan_value(handle, 1), integer(source, "height", 1, 32768).to_int())
  let video = plan_clips(plan, "video")
  let audio = plan_clips(plan, "audio")
  assert_eq(media_plan_value(handle, 2), video.length())
  assert_eq(media_plan_value(handle, 3), audio.length())
  assert_eq(media_plan_value(handle, 4), if plan["preset"] == Json("quality") { 1 } else { 0 })
  assert_eq(media_plan_value(handle, 5), if plan["muted"] == Json(true) { 1 } else { 0 })
  assert_eq(media_plan_number(handle, 0), integer(plan, "outputDurationTicks", 0, max_ticks))
  assert_eq(media_plan_number(handle, 1), integer(source, "durationMs", 34, 604800000))
  match plan["crop"] {
    Object(crop) => {
      assert_eq(media_plan_number(handle, 2), integer(crop, "x", 0, 32768))
      assert_eq(media_plan_number(handle, 3), integer(crop, "y", 0, 32768))
      assert_eq(media_plan_number(handle, 4), integer(crop, "width", 2, 32768))
      assert_eq(media_plan_number(handle, 5), integer(crop, "height", 2, 32768))
    }
    Null => {
      assert_eq(media_plan_number(handle, 2), 0)
      assert_eq(media_plan_number(handle, 3), 0)
      assert_eq(media_plan_number(handle, 4), integer(source, "width", 1, 32768))
      assert_eq(media_plan_number(handle, 5), integer(source, "height", 1, 32768))
    }
    _ => abort("invalid crop")
  }
  for pair in [(0, video), (1, audio)] {
    let (kind, clips) = pair
    for index, value in clips {
      let clip = object(value)
      assert_eq(media_plan_clip_number(handle, kind, index, 0), integer(clip, "startTicks", 0, max_ticks))
      assert_eq(media_plan_clip_number(handle, kind, index, 1), integer(clip, "sourceStartTicks", 0, max_ticks))
      assert_eq(media_plan_clip_number(handle, kind, index, 2), integer(clip, "sourceEndTicks", frame_ticks, max_ticks))
      assert_eq(media_plan_clip_number(handle, kind, index, 3), integer(clip, "durationTicks", frame_ticks, max_ticks))
    }
  }
  media_plan_close(handle)
}

///|
test "media plan ABI stays equal to the document plan across edits undo and redo" {
  let id = test_session(12000)
  assert_media_plan_matches(id)
  ignore(split_at(id, "v1", 360000))
  assert_media_plan_matches(id)
  ignore(edit(id, { "type": "move", "clipId": "v2", "startTicks": 540000 }))
  assert_media_plan_matches(id)
  ignore(simple(id, "remove", "v2"))
  assert_media_plan_matches(id)
  ignore(edit(id, @json.parse("{\"type\":\"undo\"}")))
  assert_media_plan_matches(id)
  ignore(
    edit(id, @json.parse("{\"type\":\"setSpeed\",\"clipId\":\"v1\",\"rate\":{\"num\":3,\"den\":1}}")),
  )
  assert_media_plan_matches(id)
  ignore(simple(id, "unlink", "a1"))
  assert_media_plan_matches(id)
  ignore(edit(id, @json.parse("{\"type\":\"offset\",\"clipId\":\"a1\",\"deltaTicks\":3000}")))
  assert_media_plan_matches(id)
  ignore(edit(id, @json.parse("{\"type\":\"mute\",\"muted\":true}")))
  assert_media_plan_matches(id)
  ignore(
    edit(id, @json.parse("{\"type\":\"crop\",\"crop\":{\"x\":10,\"y\":20,\"width\":500,\"height\":300}}")),
  )
  assert_media_plan_matches(id)
  ignore(edit(id, @json.parse("{\"type\":\"undo\"}")))
  assert_media_plan_matches(id)
  ignore(edit(id, @json.parse("{\"type\":\"redo\"}")))
  assert_media_plan_matches(id)
  close(id)
}
