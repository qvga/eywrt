///|
using @rabbita {type Html, type Val}

///|
using @html {div, h1, p}

///|
fn app() -> Val[Html] {
  Val::constant(
    div([h1("eywrt"), p("Devices, VLANs and WireGuard for OpenWrt.")]),
  )
}

///|
fn main {
  @rabbita.new(app).mount("app")
}
