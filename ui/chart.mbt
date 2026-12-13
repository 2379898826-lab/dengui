///|
/// The line uses the sample range, while bars and areas include zero.
#derive(Eq, Debug)
pub(all) enum UiChartKind {
  Line
  Area
  Bars
}

///|
/// Plot one ordered series with 1 to 256 integer samples. Pass an explicit
/// range to keep the scale fixed across updates. A filled chart must include
/// zero. The original signed values stay available to an agent.
/// The host only paints the resulting shapes.
///
/// `@ui.chart("visits", Literal("Visits"), Literal("Peak 42"), [15,42,23], kind=Area)`
pub fn chart(
  id : String,
  title : UiText,
  summary : UiText,
  values : Array[Int32],
  kind~ : UiChartKind = Line,
  height~ : Int32 = 144,
  range? : (Int32, Int32),
  style~ : UiStyle = UiStyle::default(),
  color? : UiPaint,
) -> Result[UiItem, String] {
  let count = values.length()
  guard count >= 1 && count <= 256 else {
    return Err("expected 1 to 256 chart values")
  }
  let mut low = values[0]
  let mut high = values[0]
  for n in values {
    low = low.min(n)
    high = high.max(n)
  }
  if kind != Line {
    low = low.min(0)
    high = high.max(0)
  }
  if range is Some((start, end)) {
    guard start < end && start <= low && high <= end else {
      return Err("chart range must include all samples and the fill baseline")
    }
    low = start
    high = end
  }
  // Widen before subtracting. A chart can contain both Int32 extrema.
  let span = high.to_int64() - low.to_int64()
  fn y(value : Int32) -> Int32 {
    if span == 0L {
      500
    } else {
      60 +
      (((high.to_int64() - value.to_int64()) * 880L + span / 2L) / span).to_int()
    }
  }
  let ink = color.unwrap_or(paint(style.light.accent, dark=style.dark.accent))
  let guides = paint(style.light.muted, dark=style.dark.muted, opacity=15)
  let shapes : Array[UiShape] = []
  for h in [60, 280, 500, 720, 940] {
    shapes.push(stroke([(24, h), (976, h)], guides, width=1))
  }
  let zero = y(low.max(0).min(high))
  if low <= 0 && high >= 0 && low < high {
    shapes.push(
      stroke([(24, zero), (976, zero)], { ..guides, opacity: 45, }, width=1),
    )
  }
  if kind == Bars {
    for i, value in values {
      if value != 0 {
        let top = y(value)
        let left = 24 + 952 * (10 * i + 1) / (count * 10)
        let right = 24 + 952 * (10 * i + 9) / (count * 10)
        shapes.push(
          fill([(left, zero), (left, top), (right, top), (right, zero)], ink),
        )
      }
    }
  } else {
    let points = Array::makei(count, i => {
      let x = if count == 1 { 500 } else { 24 + 952 * i / (count - 1) }
      (x, y(values[i]))
    })
    if count > 1 {
      if kind == Area {
        let region = [(24, zero)]
        region.append(points)
        region.push((976, zero))
        shapes.push(fill(region, { ..ink, opacity: ink.opacity * 16 / 100, }))
      }
      shapes.push(stroke(points, ink, width=3))
    }
    let (x, last) = points[count - 1]
    shapes.push(
      dot(x, last, { ..ink, opacity: ink.opacity * 20 / 100, }, radius=8),
    )
    shapes.push(dot(x, last, ink, radius=4))
  }
  checked_graphic(id, title, summary, shapes, height, Some(values.copy()))
}
