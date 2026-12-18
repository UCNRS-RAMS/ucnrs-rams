import { Controller } from "@hotwired/stimulus"

// Picks "Another project" in the publication lead confirm modal as soon as
// the reviewer starts searching, so the search result is what gets saved.
export default class extends Controller {
  static targets = ["otherChoice"]

  declare otherChoiceTarget: HTMLInputElement

  chooseOther() {
    this.otherChoiceTarget.checked = true
  }
}
