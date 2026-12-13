///|
#export_name("newIndex")
pub fn new_index(count : Int32, estimate : Double) -> @ui.MeasuredRows {
  @ui.MeasuredRows::new(count, estimate~)
}

///|
#export_name("measure")
pub fn measure(rows : @ui.MeasuredRows, index : Int32, height : Double) -> Bool {
  rows.measure(index, height)
}

///|
#export_name("anchor")
pub fn anchor(
  rows : @ui.MeasuredRows,
  scroll : Double,
  viewport : Double,
  limit : Double,
  gap : Double,
) -> @ui.RowAnchor {
  rows.anchor(scroll~, viewport~, extent_limit=limit, gap~)
}

///|
#export_name("anchorAt")
pub fn anchor_at(index : Int32) -> @ui.RowAnchor {
  @ui.RowAnchor::at(index)
}

///|
#export_name("restore")
pub fn restore(
  rows : @ui.MeasuredRows,
  anchor : @ui.RowAnchor,
  viewport : Double,
  limit : Double,
) -> Double {
  rows.restore(anchor, viewport~, extent_limit=limit)
}

///|
#export_name("windowFor")
pub fn window_for(
  rows : @ui.MeasuredRows,
  scroll : Double,
  viewport : Double,
  overscan : Int32,
  limit : Double,
) -> String {
  Json(rows.window(scroll~, viewport~, overscan~, extent_limit=limit)).stringify()
}
