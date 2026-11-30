///|
using @rabbita {type Html, type Val}

///|
fn app() -> Val[Html] {
  let (model, emit) = @rabbita.create_state(LoggedOut(Login::empty()), update~)
  model.view(model => view(model, emit))
}

///|
fn main {
  @rabbita.new(app).mount("app")
}
