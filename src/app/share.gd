class_name Share
## Handing a text on: to the clipboard, or to another app through the sheet phones have for that.

const PAGE := "https://kaiec-games.github.io/exile-dodo/"
## Browsers allow both only right after a tap. The old way of copying also works inside a frame that may not use the new one.
const COPY := """(function(text, done) {
	let ok = false
	const put = e => { e.clipboardData.setData('text/plain', text); e.preventDefault(); e.stopImmediatePropagation(); ok = true }
	document.addEventListener('copy', put, true)
	try { ok = document.execCommand('copy') && ok } catch (e) { ok = false }
	document.removeEventListener('copy', put, true)
	if (ok) done(true)
	else if (navigator.clipboard) navigator.clipboard.writeText(text).then(() => done(true), () => done(false))
	else done(false)
})"""
const CAN_SEND := """(function() {
	const p = document.permissionsPolicy || document.featurePolicy
	return !!navigator.share && (!p || !p.features().includes('web-share') || p.allowsFeature('web-share'))
})()"""
const SEND := """(function(text, done) {
	navigator.share({ text }).catch(e => { if (e.name !== 'AbortError') done(false) })
})"""

static var _back: JavaScriptObject # has to be kept until the browser answers

## Calls done(true) once the text is in the clipboard, done(false) if that is not allowed.
static func copy(text: String, done: Callable) -> void:
	if Device.web:
		_ask(COPY, text, done)
	else:
		DisplayServer.clipboard_set(text)
		done.call(true) # asking would not help: Android hands the new text out only later

static func can_send() -> bool:
	if Device.web:
		return bool(JavaScriptBridge.eval(CAN_SEND))
	return Engine.has_singleton("AndroidRuntime") or OS.get_cmdline_user_args().has("--share") # pretends, for pictures

## Opens the sheet; calls failed if there is none after all.
static func send(text: String, failed: Callable) -> void:
	if Device.web:
		_ask(SEND, text, func(_ok: bool): failed.call())
		return
	var kind: Variant = JavaClassWrapper.wrap("android.content.Intent")
	var intent: Variant = kind.Intent()
	intent.setAction(kind.ACTION_SEND)
	intent.setType("text/plain")
	intent.putExtra(kind.EXTRA_TEXT, text)
	Engine.get_singleton("AndroidRuntime").getActivity().startActivity(kind.createChooser(intent, ""))
	if JavaClassWrapper.get_exception():
		failed.call()

static func _ask(script: String, text: String, done: Callable) -> void:
	_back = JavaScriptBridge.create_callback(func(a: Array): done.call(bool(a[0])))
	JavaScriptBridge.get_interface("window").exileDone = _back
	JavaScriptBridge.eval("%s(%s, window.exileDone)" % [script, JSON.stringify(text)], true)
