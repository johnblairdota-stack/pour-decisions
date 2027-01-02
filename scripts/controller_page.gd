## The phone controller page served by phones.gd, in the Site Kit look (the
## TV's button prompts use the same colours, shapes, motion and buzzes).
##
##   Lobby    pick your job (jobs other people have are greyed with their P
##            tag), hold LOCK IN; then today's crew and the countdown.
##   On site  the Job Ticket: a stick zone on the left that never covers
##            anything else, your job ticket in the middle with the step
##            you're on lit up, A / B / X / Y on the right. Tap the ticket's
##            header to flip it and swap to a job a bot's doing (hold to
##            confirm). The pump operator's ticket carries the live gauge.
##   Nudges   the edge glows when the game's waiting on you, then a ghost
##            thumb shows which button, then the leading hand helps.
## (No backslashes in here: GDScript would read them as escapes.)
extends RefCounted

const MANIFEST := '{"name": "Pour Decisions controller", "short_name": "Pour Decisions", "start_url": "/", "display": "fullscreen", "orientation": "landscape", "background_color": "#0b0c10", "theme_color": "#0b0c10", "icons": [{"src": "/icon.png", "sizes": "192x192", "type": "image/png"}]}'

static func html(ws_port: int) -> String:
	return PAGE.replace("__WS_PORT__", str(ws_port)).replace("__ICONS__", JSON.stringify(_icons()))

const Icons := preload("res://scripts/icons.gd")
static var _icon_uris := {}

## The jobs' icons as PNG data (white on clear, tinted on the phone through a
## mask), the same ones the TV draws on the hats.
static func _icons() -> Dictionary:
	if _icon_uris.is_empty():
		for role in Icons.ROLES + ["rigger", "dogger", "crane"]:   # (and the climb-day trades' hats)
			var png: PackedByteArray = Icons.texture(role, 96).get_image().save_png_to_buffer()
			_icon_uris[role] = "data:image/png;base64," + Marshalls.raw_to_base64(png)
	return _icon_uris

const PAGE := """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no,viewport-fit=cover">
<meta name="theme-color" content="#0b0c10">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<meta name="apple-mobile-web-app-title" content="Pour Decisions">
<link rel="manifest" href="/manifest.json">
<link rel="apple-touch-icon" href="/icon.png">
<title>Pour Decisions controller</title>
<style>
@font-face{font-family:"Barlow Condensed";src:url(/font/head.ttf) format("truetype");font-weight:800;font-display:swap}
@font-face{font-family:"Barlow";src:url(/font/body.ttf) format("truetype");font-weight:600;font-display:swap}
:root{--bg:#0b0c10;--card:#15171d;--track:#1a1d24;--bone:#f4f2ec;--muted:#9a978f;--dim:#5d606b;--gold:#ffd23f;--alarm:#ff3b2f;--done:#4fb36b;--paper:#f3efe4;--job:#ffc72c;--me:#3d8bff}
*{box-sizing:border-box;-webkit-tap-highlight-color:transparent;user-select:none;-webkit-user-select:none;touch-action:none}
html,body{margin:0;height:100%;touch-action:none;-webkit-text-size-adjust:100%;text-size-adjust:100%;overscroll-behavior:none;position:fixed;inset:0;width:100%;background:var(--bg);color:var(--bone);font-family:Barlow,system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;font-weight:600;overflow:hidden}
.hd{font-family:"Barlow Condensed","Arial Narrow",system-ui,sans-serif;font-weight:800}
button{font:inherit;color:inherit;border:0;background:none;padding:0;cursor:pointer}
.screen{position:fixed;inset:0;display:none}
.screen.on{display:block}
#fx{position:fixed;inset:0;width:100%;height:100%;pointer-events:none;z-index:40}
/* --- the edge glow: the game's waiting on you (job colour), gold moment, alarm */
#edge{position:fixed;inset:0;pointer-events:none;z-index:25;opacity:0;transition:opacity .3s;box-shadow:inset 0 0 0 .8vmin var(--glow,var(--job)),inset 0 0 7vmin var(--glow,var(--job))}
#edge.on{opacity:1;animation:edge 1.2s ease-in-out infinite}
#edge.alarm{--glow:var(--alarm);opacity:1;animation:edgefast .3s linear infinite}
@keyframes edge{0%,100%{opacity:.45}50%{opacity:1}}
@keyframes edgefast{0%,100%{opacity:.3}50%{opacity:1}}
/* --- toast */
#toast{position:fixed;left:50%;top:2vmin;transform:translate(-50%,-160%);background:var(--card);border:2px solid #3a3d47;border-radius:99px;padding:1.4vmin 3.4vmin;font-size:3.6vmin;z-index:40;transition:transform .3s cubic-bezier(.3,1.5,.5,1)}
#toast.on{transform:translate(-50%,0)}
/* --- top bar bits */
.pausebtn{position:absolute;left:2vmin;top:2.6vmin;width:11vmin;height:10vmin;border-radius:2.6vmin;border:1px solid #3a3d47;background:var(--card);display:flex;align-items:center;justify-content:center;z-index:12}
.pausebtn svg{width:4.6vmin;height:4.6vmin}
.pausebtn.down{transform:scale(.92);background:#2a2d36}
#fs{position:fixed;right:2vmin;top:2.6vmin;width:10vmin;height:10vmin;border-radius:2.6vmin;border:1px solid #3a3d47;background:rgba(21,23,29,.8);display:none;align-items:center;justify-content:center;z-index:12}
#fs svg{width:5vmin;height:5vmin}
/* --- play: stick zone */
#zone{position:absolute;left:1.6vw;top:18vh;width:31vw;bottom:3vh;border:2px dashed #23262e;border-radius:5vmin}
#zone .lbl{position:absolute;left:3vmin;bottom:2.4vmin;font-size:2.6vmin;color:#3a3e4a;letter-spacing:.08em;text-transform:uppercase}
#zone.off{opacity:.35}
#base{position:absolute;width:38vmin;height:38vmin;border-radius:50%;border:2px solid #3a3e4a;left:50%;top:50%;transform:translate(-50%,-50%);transition:border-color .2s,box-shadow .2s;pointer-events:none}
#base.on{border-color:rgba(255,255,255,.55);box-shadow:inset 0 0 6vmin rgba(255,255,255,.08)}
#wedge{position:absolute;inset:-2px;border-radius:50%;opacity:0;background:conic-gradient(from -30deg,var(--job),transparent 60deg,transparent 360deg);-webkit-mask:radial-gradient(farthest-side,transparent 82%,#000 84%);mask:radial-gradient(farthest-side,transparent 82%,#000 84%)}
/* dogman: the crane's calls round the stick */
.call{position:absolute;left:50%;top:50%;display:none;font-family:"Barlow Condensed",sans-serif;font-weight:800;font-size:3.2vmin;line-height:1;text-align:center;white-space:pre;color:#e8e6df;background:rgba(12,14,18,.88);border:1px solid #3a3e4a;padding:.8vmin 1.4vmin;border-radius:2vmin}
.call.lit{color:#111;background:#ffd23f;border-color:#ffd23f}
#zone.dog .call{display:block}
#zone.dog .lbl{color:#ff8a80}
#knob{position:absolute;width:16vmin;height:16vmin;border-radius:50%;background:radial-gradient(circle at 40% 35%,#ffffff,#d9d5cb);box-shadow:0 1.2vmin 0 #8f8a7e,0 2vmin 4vmin rgba(0,0,0,.6);left:50%;top:50%;transform:translate(-50%,-50%)}
/* --- knocked off: drag the right side to look; in a ute, pedals and the 4x4 dash */
#lookpad{display:none;position:absolute;left:34vw;right:0;top:16vh;bottom:0;z-index:1;touch-action:none}
#lookpad .lbl{position:absolute;left:3vmin;top:1vmin;font-size:2.6vmin;color:#4a4e5c;letter-spacing:.08em;text-transform:uppercase}
#ldot{position:absolute;width:13vmin;height:13vmin;margin:-6.5vmin 0 0 -6.5vmin;border-radius:50%;border:2px solid rgba(255,255,255,.55);background:rgba(255,255,255,.08);display:none;pointer-events:none}
#lookpad.on #ldot{display:block}
body.roam #lookpad{display:block}
body.roam #pad{pointer-events:none;z-index:2}
body.roam #pad .btn,body.roam #mpad{pointer-events:auto}
body.roam #Y,body.roam #B{display:none}
body.roam .btn .verb{display:none !important}
.rl{display:none;position:absolute;left:50%;top:100%;margin-top:2.4vmin;transform:translateX(-50%);padding:.6vmin 2vmin;border-radius:99px;background:rgba(26,29,36,.94);border:1px solid #3a3d47;font-family:"Barlow Condensed",sans-serif;font-weight:800;font-size:3.4vmin;color:var(--bone);white-space:nowrap;pointer-events:none}
body.roam .rl{display:block}
.rl:empty{display:none !important}
body.roam .btn.rgold{--face:#ffd23f;--lip:#b17a00;--ink:#2a1d00}
body.roam .btn.rgold .face{animation:goldbeat .3s ease-in-out infinite}
body.roam .btn.rgold .rl{color:var(--gold);border-color:var(--gold)}
body.roam.drive #A{left:-62%;top:56%;width:22vmin;height:22vmin}
body.roam.drive #A .face span{font-size:11vmin}
body.roam.drive #X{left:-104%;top:62%;width:15vmin;height:15vmin}
#rback{display:none;position:absolute;right:14vmin;top:2.6vmin;height:10vmin;padding:0 3vmin;border-radius:2.6vmin;border:1px solid #3a3d47;background:var(--card);color:#ff8b80;font-family:"Barlow Condensed",sans-serif;font-weight:800;font-size:3.6vmin;letter-spacing:.04em;align-items:center;overflow:hidden;z-index:12}
#rback .fill{position:absolute;left:0;top:0;bottom:0;width:0;background:rgba(255,90,95,.3)}
#rback.down .fill{width:100%;transition:width .8s linear}
#rback span{position:relative}
body.roam #rback{display:flex}
#dash{display:none;position:absolute;left:30vw;top:2.6vmin;gap:1.6vmin;z-index:12}
body.roam.drive #dash{display:flex}
.dc{position:relative;overflow:hidden;min-width:17vmin;height:11vmin;padding:0 2.4vmin;border-radius:2.6vmin;border:2px solid #3a3d47;background:var(--card);color:var(--bone);display:flex;flex-direction:column;align-items:center;justify-content:center;line-height:1}
.dc b{position:relative;font-family:"Barlow Condensed",sans-serif;font-weight:800;font-size:5vmin}
.dc small{position:relative;font-size:2.2vmin;letter-spacing:.06em;color:#8d91a0;margin-top:.5vmin;white-space:nowrap}
.dc.on{border-color:var(--gold);color:var(--gold)}
.dc.down{transform:scale(.94)}
.dc .fill{position:absolute;left:0;top:0;bottom:0;width:0;background:rgba(255,210,63,.25)}
#pedals{display:none}
body.roam.drive #pedals{display:block}
.pedal{position:absolute;z-index:3;border-radius:3.6vmin;background:#2a2d36;border:2px solid var(--pc);color:var(--pc);display:flex;flex-direction:column;align-items:center;justify-content:flex-end;padding-bottom:2.6vmin;box-sizing:border-box;overflow:hidden;touch-action:none;box-shadow:0 1.2vmin 0 #15171d}
.pedal b{position:relative;font-family:"Barlow Condensed",sans-serif;font-weight:800;font-size:5vmin;letter-spacing:.06em}
.pedal small{position:relative;font-size:2.2vmin;color:#8d91a0;letter-spacing:.04em;margin-top:.6vmin;white-space:nowrap}
.pedal .pf{position:absolute;left:0;right:0;bottom:0;height:0;background:color-mix(in srgb,var(--pc) 30%,transparent)}
.pedal.down{transform:translateY(.8vmin);box-shadow:0 .4vmin 0 #15171d}
#brake{--pc:#ff5a5f;left:67vw;width:13vw;top:47vh;bottom:4vh}
#brake b{font-size:4.6vmin;line-height:1;text-align:center}
#brake small{font-size:1.9vmin;letter-spacing:0}
#gas{--pc:#7cd992;left:82vw;width:15vw;top:16vh;bottom:4vh}
body.roam #ticket,body.roam #helping{display:none}
/* --- on the boom remote: the stick's which way, a SPEED bar (like the ute's gas) how fast */
#speed{display:none;--pc:#ffd23f;left:86vw;width:12vw;top:16vh;bottom:4vh}
body.boomsp #speed{display:flex}
#speed .whip{position:absolute;left:0;right:0;top:0;height:24%;background:repeating-linear-gradient(135deg,rgba(255,90,95,.28) 0 2vmin,transparent 2vmin 4vmin);border-bottom:2px dashed #ff5a5f}
#speed .whip span{position:absolute;left:0;right:0;top:1.4vmin;text-align:center;font-family:"Barlow Condensed",sans-serif;font-weight:800;font-size:3vmin;color:#ff8a80;letter-spacing:.06em}
body.boomsp #X,body.boomsp #Y{display:none}
body.boomsp #A{left:0;top:46%;width:24vmin;height:24vmin}
body.boomsp #B{left:22%;top:12%}
/* --- climb days: the dogman's landing view, a tag hand's line gauge (over the ticket's top) */
#climbp{position:absolute;left:34vw;width:33vw;top:2.6vmin;z-index:6;display:none;background:#0c0e12;border:2px solid #23262e;border-radius:4vmin;padding:2vmin;box-sizing:border-box}
#climbp.on{display:block}
#dialbox{display:flex;align-items:center;gap:2vmin}
#dial{display:none;width:28vmin;height:28vmin}
#dialv{font-size:5vmin;color:#ffd23f}
#tagg{display:none}
#tagg .row{display:flex;justify-content:space-between;font-size:5vmin}
#tagtrack{position:relative;height:4vmin;border-radius:2vmin;overflow:hidden;display:flex;margin:1.6vmin 0}
#tagtrack i{display:block;height:100%}
#tagtrack .s{width:30%;background:#5a6170}#tagtrack .w{width:45%;background:#4fb36b}#tagtrack .t{width:25%;background:#ff3b2f}
#tagbar{position:absolute;top:-0.5vmin;bottom:-0.5vmin;width:1.2vmin;margin-left:-0.6vmin;background:#fff;border-radius:1vmin}
#tagleft{font-size:3.2vmin;color:#b9b6ad}
/* --- play: the ticket */
#ticket{position:absolute;left:34vw;width:33vw;top:2.6vmin;bottom:2.6vmin;border-radius:4.6vmin;background:var(--paper);color:#1b1a17;overflow:hidden;display:flex;flex-direction:column;box-shadow:0 3vmin 7vmin rgba(0,0,0,.5);transition:transform .45s cubic-bezier(.3,1.3,.5,1)}
#thead{display:flex;align-items:center;gap:2.4vmin;background:var(--job);color:#111;padding:2.2vmin 2.8vmin;text-align:left;width:100%}
#thead svg.hat{width:8vmin;height:7vmin;flex-shrink:0}
#thead .tt{display:flex;flex-direction:column;line-height:1;flex-grow:1;min-width:0}
#thead .k{font-size:3vmin;letter-spacing:.08em;opacity:.8}
#thead .n{font-size:6.4vmin;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
#thead .sw{display:flex;align-items:center;gap:1vmin;font-size:3vmin;background:rgba(0,0,0,.12);padding:1.4vmin 2vmin;border-radius:2.4vmin;flex-shrink:0}
#thead .sw svg{width:3.8vmin;height:3.8vmin}
#thead:active{filter:brightness(1.1)}
#goal{padding:1.6vmin 2.8vmin;font-size:3.3vmin;border-bottom:1px dashed #c9c4b5}
#docket{display:none;margin:1.4vmin 2.4vmin 0;padding:1.6vmin 2.2vmin;border-radius:2.6vmin;background:#fff;border:2px solid #1b1a17;font-size:3.6vmin;line-height:1.2}
#docket.on{display:block}
#docket .dh{display:flex;justify-content:space-between;align-items:baseline;font-size:3vmin;letter-spacing:.08em;color:#5f5a4c}
#docket table{width:100%;border-collapse:collapse;margin-top:.8vmin}
#docket td{padding:.5vmin .8vmin;font-weight:700;font-size:3.8vmin}
#docket td.l{font-family:"Barlow Condensed",sans-serif;font-size:3.2vmin;color:#5f5a4c;font-weight:800;width:1%;white-space:nowrap}
#docket td.bad{background:#ffd9d6;color:#a10d0d}
#docket .age{font-family:"Barlow Condensed",sans-serif;font-weight:800;font-size:5.4vmin}
#docket .age.warn{color:#b17a00}
#docket .age.old{color:#c41d12}
#docket .sl{margin-top:.8vmin;font-size:3.4vmin}
#docket .sl b{font-size:4.6vmin}
#steps{padding:1.6vmin 2.4vmin;display:flex;flex-direction:column;gap:1.3vmin;flex-grow:1;overflow:hidden}
.st{display:flex;gap:1.8vmin;align-items:flex-start;font-size:3.3vmin;line-height:1.25;padding:.6vmin;border-radius:2.6vmin;border:2px solid transparent}
.st .k{min-width:5.6vmin;height:5.6vmin;padding:0 1vmin;border-radius:99px;display:flex;align-items:center;justify-content:center;font-family:"Barlow Condensed",sans-serif;font-weight:800;font-size:3.4vmin;flex-shrink:0}
.st.now{background:#fff6d6;border-color:var(--gold);font-weight:700;animation:nowpulse 1.4s ease-in-out infinite}
.st.past{color:#8c887d}
.st.arw{font-size:5vmin;font-weight:800;align-items:center;gap:3vmin}
.st.arw b{font-size:11vmin;line-height:1}
.st .rd{display:block;font-size:3.4vmin;font-style:normal;font-weight:700;opacity:.8;margin-top:.6vmin}
.st.go{background:color-mix(in srgb,var(--job) 22%,#fff);border-color:var(--job);font-weight:800;font-size:4vmin;align-items:center}
.st.go svg{width:5.6vmin;height:5.6vmin;flex-shrink:0}
.st.brief{flex-direction:column;align-items:stretch;gap:1.4vmin}
.st.brief .bar{height:2.2vmin;border-radius:99px;background:#e2dccb;overflow:hidden}
.st.brief .bar i{display:block;height:100%;background:var(--gold);width:0}
#ljobs .job .q{font-size:3.3vmin;color:var(--bone);font-weight:700;line-height:1.2}
.st .v{display:block;font-size:2.8vmin;color:#7a5a00;margin-top:.4vmin}
@keyframes nowpulse{0%,100%{box-shadow:0 0 0 0 rgba(255,210,63,0)}50%{box-shadow:0 0 0 1vmin rgba(255,210,63,.3)}}
#tfoot{padding:1.4vmin 2.8vmin 2vmin;background:#e6e0d0;font-size:2.8vmin;color:#4d4a42}
#tfoot b{color:#1b1a17}
/* climb days: the smoko order on the ticket */
#smoko{display:none;padding:1.2vmin 2.4vmin;border-bottom:1px dashed #c9c4b5;background:#fff3dc}
#smoko.on{display:block}
#smoko .h{font-size:3vmin;margin-bottom:1vmin}
#smoko .row{display:flex;gap:1.2vmin}
#smoko button{flex:1;font-size:2.7vmin;line-height:1.1;padding:1.2vmin .6vmin;border-radius:2vmin;border:2px solid #c9c4b5;background:#fff;color:#1b1a17;font-weight:700}
#smoko button.on{border-color:var(--gold);background:#ffe9a6}
#smoko.lock button{opacity:.55}
#smoko.lock button.on{opacity:1}
/* pump: the live gauge on the ticket */
#gauge{display:none;position:relative;width:34vmin;height:25vmin;margin:1.4vmin auto 0}
#gauge svg{width:100%;height:20vmin;display:block}
#gauge .read{position:absolute;left:0;right:0;bottom:0;text-align:center;font-size:4.6vmin;line-height:1}
#needle{transform-origin:50px 50px;transition:transform .15s}
.pump #gauge{display:block}
.pump #steps{gap:.6vmin}
.pump #goal{display:none}
/* --- play: the buttons */
#pad{position:absolute;left:68vw;right:0;top:0;bottom:0}
.btn{position:absolute;--p:-1;--s:1;--face:#3fe0c5;--lip:#1b8a6e;--ink:#04281f;--hi:#3fe0c5}
.face{position:absolute;inset:0;border-radius:50%;display:flex;align-items:center;justify-content:center;font-family:"Barlow Condensed",sans-serif;font-weight:800;color:var(--ink);background:radial-gradient(circle at 40% 30%,color-mix(in srgb,var(--face) 60%,#fff),var(--face) 62%);box-shadow:0 1.4vmin 0 var(--lip),0 2.6vmin 4vmin rgba(0,0,0,.5);transform:translateY(0) scale(var(--s));transition:transform .2s cubic-bezier(.3,1.8,.5,1);overflow:hidden}
.face span{position:relative;font-size:9vmin;line-height:1;z-index:2}
.face .wet{position:absolute;left:0;right:0;bottom:0;height:0;background:linear-gradient(#b9b5ac,#8f8b82);opacity:.75;z-index:1;transition:height .1s linear}
.face .wet::before{content:"";position:absolute;left:-10%;right:-10%;top:-1.2vmin;height:2.4vmin;border-radius:50%;background:#b9b5ac}
.btn.down .face{transform:translateY(1.1vmin) scale(.9);box-shadow:0 .3vmin 0 var(--lip),0 0 6vmin color-mix(in srgb,var(--face) 50%,transparent);transition:transform .09s ease-out,box-shadow .09s}
.btn.boing .face{animation:boing .38s cubic-bezier(.3,1.6,.5,1)}
@keyframes boing{0%{transform:translateY(1.1vmin) scale(.9)}45%{transform:translateY(-.5vmin) scale(1.06)}100%{transform:translateY(0) scale(1)}}
.ring{position:absolute;inset:-2.6vmin;border-radius:50%;opacity:0;background:conic-gradient(var(--ringc,#fff) calc(var(--p) * 1turn),var(--track) 0);-webkit-mask:radial-gradient(farthest-side,transparent calc(100% - 1.4vmin),#000 calc(100% - 1.3vmin));mask:radial-gradient(farthest-side,transparent calc(100% - 1.4vmin),#000 calc(100% - 1.3vmin))}
.btn.hold .ring{opacity:1}
.verb{position:absolute;left:50%;top:100%;margin-top:3.2vmin;display:flex;align-items:center;gap:1.2vmin;padding:.8vmin 2.4vmin .8vmin 1.6vmin;border-radius:99px;background:rgba(26,29,36,.94);font-family:"Barlow Condensed",sans-serif;font-weight:800;font-size:3.6vmin;color:var(--bone);white-space:nowrap;opacity:0;transform:translate(-50%,-1.5vmin) scale(.85);transition:opacity .15s,transform .2s cubic-bezier(.3,1.8,.5,1);pointer-events:none}
.verb i{width:2vmin;height:2vmin;border-radius:50%;background:var(--job);flex-shrink:0}
.btn.cue .verb{opacity:1;transform:translate(-50%,0) scale(1)}
.btn.cue .face{animation:breathe 2.4s ease-in-out infinite}
.btn.cue.urgent .face{animation:urgent .5s ease-in-out infinite}
.btn.cue.alarm{--face:#ff3b2f;--lip:#8e1c14;--ink:#fff}
.btn.cue.alarm .face{animation:shake .15s linear infinite}
.btn.cue.alarm .verb{color:#ff8b80;box-shadow:0 0 0 2px var(--alarm)}
.btn.cue.alarm .verb i{background:var(--alarm)}
.btn.gold{--face:#ffd23f;--lip:#b17a00;--ink:#2a1d00;--ringc:#ffd23f}
.btn.gold .face{animation:goldbeat .3s ease-in-out infinite;box-shadow:0 1.4vmin 0 var(--lip),0 0 0 calc(1.2vmin * var(--gl,1)) rgba(255,210,63,.35),0 0 calc(8vmin * var(--gl,1)) rgba(255,210,63,calc(.8 * var(--gl,1)))}
.btn.gold.faint .face{animation:none}
.btn.gold .verb{color:var(--gold);box-shadow:0 0 0 2px var(--gold);text-transform:uppercase}
.btn.down .face,.btn.boing .face{animation-name:none}
.btn.down.gold .face{animation:none}
.btn.dim .face{filter:saturate(.5) brightness(.6)}
@keyframes breathe{0%,100%{transform:scale(1)}50%{transform:scale(1.06)}}
@keyframes urgent{0%,100%{transform:scale(1)}50%{transform:scale(1.14)}}
@keyframes goldbeat{0%,100%{transform:scale(1.04)}50%{transform:scale(1.14)}}
@keyframes shake{0%,100%{transform:translate(0,0)}25%{transform:translate(-.6vmin,.3vmin)}50%{transform:translate(.4vmin,-.4vmin)}75%{transform:translate(-.4vmin,.4vmin)}}
#Y{width:17vmin;height:17vmin;left:36%;top:6%;--face:#ffc23d;--lip:#b17a00;--ink:#2a1d00}
#B{width:17vmin;height:17vmin;left:70%;top:20%;--face:#ff5a5f;--lip:#9b2525;--ink:#2b0606}
#X{width:17vmin;height:17vmin;left:2%;top:36%;--face:#9b6bff;--lip:#5a35b0;--ink:#1b0d3a}
#A{width:27vmin;height:27vmin;left:30%;top:43%;--face:#3fe0c5;--lip:#1b8a6e;--ink:#04281f}
#A .face span{font-size:13vmin}
/* --- the move pad (motion.gd): a job that's a real move, not a press, swaps A for this */
#mpad{position:absolute;left:2%;top:27%;width:54vmin;height:54vmin;border-radius:50%;background:#15171d;display:none;touch-action:none;z-index:3}
#mpad canvas{position:absolute;inset:0;width:100%;height:100%}
#mpad .lbl{position:absolute;left:-10%;right:-10%;top:-6.5vmin;white-space:nowrap;text-align:center;font-family:"Barlow Condensed","Arial Narrow",system-ui,sans-serif;font-weight:800;font-size:5vmin;color:var(--gold);pointer-events:none}
#mswap{position:absolute;left:4%;bottom:2%;display:none;transition:box-shadow .5s;z-index:4;background:#1a1d24;color:var(--bone);border-radius:99px;padding:1.6vmin 3vmin;font-family:"Barlow Condensed","Arial Narrow",system-ui,sans-serif;font-weight:800;font-size:3.6vmin}
body.mvask #mswap{display:block}
#mswap.holding{box-shadow:inset 0 0 0 .6vmin var(--gold),0 0 0 1vmin rgba(255,210,63,.35)}
body.mv #mpad{display:block}
body.mv #A{display:none}
/* during a move, B ("let go") goes up out of the pad's way and needs a short hold, so a flick can't drop the job */
body.mv #B{left:auto;right:1%;top:1%;width:13vmin;height:13vmin}
body.mv #B .face span{font-size:6vmin}
body.mv #B::after{content:"HOLD";position:absolute;right:0;top:100%;transform:translate(0,.5vmin);text-align:right;font:800 2.8vmin "Barlow Condensed","Arial Narrow",sans-serif;color:#ff8a8d;white-space:nowrap;pointer-events:none}
body.mv #B.nope::after{content:"HOLD IT";color:#ff5a5f;font-size:3.6vmin;white-space:nowrap}
body.mv #B.nope{animation:bnope .35s}
@keyframes bnope{0%,100%{transform:translateX(0)}25%{transform:translateX(-1vmin)}75%{transform:translateX(1vmin)}}
#mswap.offer{animation:offer 1s ease-in-out infinite;background:#3a2f0b;color:var(--gold)}
@keyframes offer{50%{transform:scale(1.12)}}
body.haul2 #zone{border-color:var(--gold)}
#zcv{position:absolute;inset:0;width:100%;height:100%;display:none;pointer-events:none}
body.crane #zcv{display:block}
body.crane #zone #base{display:none}
body.crane #zone{border-color:#3a3d46}
#cchips{position:fixed;display:none;transform:translateX(-50%);gap:2vmin;z-index:5}
body.dogr #cchips{display:flex}
#cchips div{background:#1a1d24;border:.5vmin solid #7cd992;color:#7cd992;border-radius:2vmin;padding:1.2vmin 2.6vmin;font:800 3.8vmin "Barlow Condensed","Arial Narrow",sans-serif;touch-action:none;white-space:nowrap}
#cchips div.on{background:#ffd23f;color:#1b1a17;border-color:#ffd23f}
body.haul2 #zone .lbl{color:var(--gold);font-size:3.6vmin}
body.mv #B.holding{box-shadow:0 0 0 1.2vmin rgba(255,90,95,.5);transition:box-shadow .4s}
body.mv #X.cue,body.mv #Y.cue{left:auto;right:1%;width:14vmin;height:14vmin}
body.mv #X.cue{top:38%}
body.mv #Y.cue{top:62%}
body.mv #X:not(.cue),body.mv #Y:not(.cue){display:none}
#Y .verb{top:50%;left:auto;right:100%;margin:0 3vmin 0 0;transform:translate(0,-50%) scale(.85)}
#Y.cue .verb{transform:translate(0,-50%) scale(1)}
#B .verb{left:auto;right:-2vmin;transform:translate(0,-1.5vmin) scale(.85)}
#B.cue .verb{transform:translate(0,0) scale(1)}
#X .verb{left:0;transform:translate(0,-1.5vmin) scale(.85)}
#X.cue{z-index:6}
#X.cue .verb{transform:translate(0,0) scale(1)}
/* a hint of a thumb, tapping the button the game's waiting on */
#ghost{position:fixed;width:16vmin;height:16vmin;pointer-events:none;z-index:26;display:none}
#ghost.on{display:block;animation:tap 1.1s ease-in-out infinite}
#ghost div{position:absolute;left:30%;top:20%;width:40%;height:62%;border-radius:45% 45% 40% 40%;background:rgba(255,255,255,.55);border:.5vmin solid rgba(255,255,255,.9);box-shadow:0 0 4vmin rgba(255,255,255,.5)}
@keyframes tap{0%,100%{transform:translate(4vmin,6vmin) scale(1);opacity:.2}45%{transform:translate(0,0) scale(.92);opacity:1}60%{transform:translate(0,0) scale(.86);opacity:1}}
#helping{position:absolute;left:34vw;width:33vw;bottom:4vmin;z-index:14;background:#ffe95a;border:0.6vmin solid #c8170f;color:#1d1a14;border-radius:3vmin;padding:1.6vmin 2.4vmin;font-size:3.1vmin;display:none}
#helping.on{display:block;animation:spray .16s infinite}
#helping b{display:block;color:#a10d0d;font-size:4.2vmin;font-weight:800;line-height:1.1;margin-bottom:.6vmin}
@keyframes spray{0%{transform:translate(0,0) rotate(-1deg)}50%{transform:translate(.4vmin,-.3vmin) rotate(1deg)}100%{transform:translate(-.3vmin,.2vmin) rotate(-.5deg)}}
/* --- swap panel */
#swap{position:absolute;left:20vw;width:60vw;top:2.6vmin;bottom:2.6vmin;border-radius:4.6vmin;background:#1b1e26;border:2px solid #3a3e4a;padding:3vmin;display:none;flex-direction:column;gap:2vmin;box-shadow:0 4vmin 9vmin rgba(0,0,0,.6);z-index:15;animation:flip .45s cubic-bezier(.3,1.3,.5,1) both}
#swap.on{display:flex}
@keyframes flip{0%{transform:perspective(160vmin) rotateY(-90deg)}100%{transform:perspective(160vmin) rotateY(0)}}
#swap .top{display:flex;align-items:center;gap:2vmin}
#swap .top .t{font-size:6vmin;flex-grow:1}
#swap .x{width:10vmin;height:10vmin;border-radius:2.6vmin;border:1px solid #3a3d47;display:flex;align-items:center;justify-content:center}
#swap .x svg{width:4.4vmin;height:4.4vmin}
#jobs{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:1.8vmin;flex-grow:1}
.job{display:flex;flex-direction:column;justify-content:center;gap:.6vmin;border-radius:3vmin;padding:1.6vmin 2vmin;text-align:left;border:2px solid var(--c);background:color-mix(in srgb,var(--c) 12%,#14161b)}
.job .n{font-family:"Barlow Condensed",sans-serif;font-weight:800;font-size:4.6vmin;color:var(--c);display:flex;align-items:center;gap:1.4vmin}
.job .n svg{width:6vmin;height:5vmin;flex-shrink:0}
.job .w{font-size:2.8vmin;color:#b9b6ad}
.job.pick{box-shadow:0 0 0 1vmin color-mix(in srgb,var(--c) 35%,transparent);transform:translateY(-.5vmin)}
.job.mine{opacity:.85}
.job.taken{border-color:#23262e;background:#14161b;opacity:.5}
.job.taken .n{color:#9a978f}
.ptag{font-family:"Barlow Condensed",sans-serif;font-weight:800;font-size:2.8vmin;padding:.2vmin 1.4vmin;border-radius:99px;color:#111;margin-left:auto}
.holdbtn{position:relative;overflow:hidden;border-radius:3vmin;background:#2a2d36;color:#fff;font-family:"Barlow Condensed",sans-serif;font-weight:800;font-size:4.8vmin;letter-spacing:.04em;padding:2.4vmin 5vmin;min-width:44vmin;box-shadow:0 1vmin 0 #15171d}
.holdbtn .fill{position:absolute;left:0;top:0;bottom:0;width:0;background:linear-gradient(90deg,#8f8b82,#b9b5ac)}
.holdbtn span{position:relative}
.holdbtn:disabled{opacity:.35}
.holdbtn.down{transform:translateY(.6vmin);box-shadow:0 .4vmin 0 #15171d}
#swap .bottom{display:flex;align-items:center;gap:3vmin}
#swap .note{font-size:3vmin;color:#9a978f;flex-grow:1}
/* --- lobby */
#lobby{padding:3vmin 4vmin;flex-direction:column;gap:2.4vmin}
#lobby.on,#locked.on{display:flex}
.row{display:flex;align-items:center;gap:2.4vmin}
.pdisc{width:9vmin;height:9vmin;border-radius:50%;display:flex;align-items:center;justify-content:center;font-family:"Barlow Condensed",sans-serif;font-weight:800;font-size:4vmin;color:#111;flex-shrink:0;box-shadow:0 .8vmin 0 rgba(0,0,0,.35)}
#lobby .t{font-size:6.6vmin;flex-grow:1}
#lobby .sub{font-size:3.4vmin;color:#b9b6ad}
#ljobs{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:2vmin;flex-grow:1}
#ljobs .job{background:#1a1c23;border-color:#2c2f39}
#ljobs .lt{grid-column:1/-1;display:flex;align-items:baseline;gap:2vmin;border-bottom:.6vmin solid var(--c);padding:.4vmin .4vmin .6vmin;margin-top:.6vmin}
#ljobs .lt b{font-size:4.4vmin;color:var(--c);text-transform:uppercase;letter-spacing:.06em}
#ljobs .lt span{font-size:3vmin;color:#9a9da6}
#ljobs .job .lbot{font-size:2.8vmin;color:#9a9da6;font-weight:400;margin-left:1vmin}
#ljobs .job .n{color:var(--bone)}
#ljobs .job .n .sq{width:7vmin;height:7vmin;border-radius:2vmin;background:var(--c);display:flex;align-items:center;justify-content:center;color:#111;flex-shrink:0}
#ljobs .job .n .sq svg{width:6.4vmin;height:5.4vmin}
#ljobs .job.mine{background:#22242c;border:3px solid var(--me);box-shadow:0 0 0 1vmin color-mix(in srgb,var(--me) 25%,transparent);transform:translateY(-.5vmin);opacity:1}
#ljobs .job.taken{opacity:.45}
.charpick{display:flex;align-items:center;gap:1.4vmin;font-size:4.2vmin}
.charpick button{width:9vmin;height:9vmin;border-radius:2.4vmin;background:#1a1c23;border:1px solid #2c2f39;font-size:4vmin}
.newbie{border-radius:2.4vmin;background:#1a1c23;border:1px solid #2c2f39;color:#b9b6ad;font-size:3.2vmin;padding:1.4vmin 2.4vmin;text-align:left;line-height:1.15;flex-shrink:0;white-space:nowrap}
.newbie b{display:block;font-size:3.8vmin;color:#fff;white-space:nowrap}
.newbie.on{background:#f5b700;border-color:#f5b700;color:#3a2a00}
.newbie.on b{color:#1a1300}
#locked{padding:5vmin 6vmin;gap:6vmin;align-items:center;background:radial-gradient(100% 120% at 25% 55%,color-mix(in srgb,var(--job) 25%,#0d0f14) 0%,#0d0f14 65%)}
#locked .left{display:flex;flex-direction:column;align-items:center;gap:2vmin;width:56vmin;flex-shrink:0}
#lhat{width:40vmin;height:33vmin;color:var(--job);animation:drop .7s cubic-bezier(.3,1.4,.5,1) both}
@keyframes drop{0%{transform:translateY(-40vmin) rotate(-25deg)}55%{transform:translateY(2vmin) rotate(4deg) scaleY(.82) scaleX(1.12)}75%{transform:translateY(-1.4vmin) scale(1)}100%{transform:translateY(0)}}
#locked .k{font-size:3.6vmin;letter-spacing:.14em;color:var(--me)}
#locked .n{font-size:9vmin;line-height:1;text-align:center}
#locked .right{flex-grow:1;display:flex;flex-direction:column;gap:1.8vmin}
#crewlist{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:1.6vmin}
.cl{display:flex;align-items:center;gap:2vmin;background:#1a1c23;border-radius:2.6vmin;padding:1.6vmin 2.4vmin;font-size:3.4vmin}
.cl i{width:2.6vmin;height:7vmin;border-radius:1vmin;flex-shrink:0}
.cl span{flex-grow:1}
.cl.bot{background:#15171c;color:#9a978f}
.cl.me{border:2px solid var(--me)}
#count{font-size:10vmin;color:var(--gold);line-height:1}
/* --- joined splash */
#joined{position:fixed;inset:0;z-index:35;background:radial-gradient(120% 140% at 30% 50%,#1d2230 0%,#0d0f14 70%);display:none;align-items:center;gap:10vmin;padding:0 12vmin}
#joined.on{display:flex}
#joined .big{width:36vmin;height:36vmin;border-radius:50%;display:flex;align-items:center;justify-content:center;font-family:"Barlow Condensed",sans-serif;font-weight:800;font-size:18vmin;color:#111;box-shadow:0 2.4vmin 0 rgba(0,0,0,.35);animation:pop .7s cubic-bezier(.3,1.6,.5,1) both;flex-shrink:0}
@keyframes pop{0%{transform:scale(.2) rotate(-20deg)}60%{transform:scale(1.15) rotate(4deg)}100%{transform:scale(1) rotate(0)}}
#joined .k{font-size:4vmin;letter-spacing:.14em;text-transform:uppercase}
#joined .t{font-size:12vmin;line-height:.95}
#joined .s{font-size:3.8vmin;color:#b9b6ad;max-width:80vmin;margin-top:2vmin}
#pdots{display:flex;gap:2vmin;margin-top:3vmin}
#pdots div{width:9.6vmin;height:9.6vmin;border-radius:50%;display:flex;align-items:center;justify-content:center;font-family:"Barlow Condensed",sans-serif;font-weight:800;font-size:4vmin;color:#111;border:2px dashed #4a4d57}
/* --- gate, rotate */
#rotate,#gate{position:fixed;inset:0;background:var(--bg);display:none;align-items:center;justify-content:center;flex-direction:column;gap:3vmin;text-align:center;padding:6vmin;font-size:5vmin;z-index:50}
#gate{display:flex;cursor:pointer}
#gate .again,#gate.back .first{display:none}#gate.back #ios{display:none!important}#gate.back .again{display:inline}
#gate b{font-family:"Barlow Condensed",sans-serif;font-weight:800;font-size:10vmin;color:var(--gold)}
#gate .go{font-family:"Barlow Condensed",sans-serif;font-weight:800;background:var(--gold);color:#2a1d00;border-radius:3vmin;padding:2.4vmin 6vmin;box-shadow:0 1.2vmin 0 #b17a00}
#ios{display:none;max-width:80vmin;font-size:3.6vmin;color:#c9c6bd;line-height:1.4;border:1.5px solid rgba(255,255,255,.18);border-radius:3vmin;padding:2.4vmin 3vmin}
/* --- sign the slab: draw in the wet concrete with a finger */
#sign{background:radial-gradient(120% 120% at 50% 0%,#2a2c33 0%,#0b0c10 70%)}
#sign .side{position:absolute;left:4vmin;top:5vmin;bottom:5vmin;width:calc(100vw - 100vmin);min-width:30vmin;display:flex;flex-direction:column;gap:2.4vmin}
#sign .k{font-size:3.6vmin;letter-spacing:.14em;color:var(--gold)}
#sign .t{font-size:9vmin;line-height:.92}
#sign .s{font-size:3.4vmin;color:#c9c6bd;line-height:1.35}
#sign .left{font-size:6vmin;margin-top:auto}
#sign .row{display:flex;gap:2vmin}
#sign .row button{flex:1;min-height:12vmin;border-radius:3vmin;font-family:"Barlow Condensed",sans-serif;font-weight:800;font-size:5vmin;background:var(--card);border:1px solid #3a3d47}
#sign .row button.go{background:#3fe0c5;color:#04281f;border:0;box-shadow:0 1vmin 0 #1b8a6e}
#sign .row button:disabled{opacity:.4}
#slab{position:absolute;right:4vmin;top:5vmin;width:90vmin;height:90vmin;border-radius:4vmin;background:radial-gradient(80% 80% at 40% 35%,#a39d92 0%,#8a857b 60%,#6f6a61 100%);box-shadow:inset 0 0 0 .6vmin rgba(255,255,255,.08)}
#slab.done{opacity:.6}
#status{position:fixed;right:3vmin;bottom:2vmin;font-size:2.6vmin;color:var(--dim);z-index:12}
@media (orientation:portrait){#rotate{display:flex}}
@media (prefers-reduced-motion:reduce){*{animation-duration:.01s!important;animation-iteration-count:1!important}}
/* --- the wallet: cash banked, and the ute shop */
#walletbtn{position:fixed;left:15vmin;top:2.6vmin;height:10vmin;padding:0 2.6vmin;border-radius:2.6vmin;border:1px solid #3a3d47;background:var(--card);display:none;align-items:center;gap:1.6vmin;z-index:12;font-size:4vmin}
#walletbtn.on{display:flex}
#walletbtn svg{width:6vmin;height:5vmin}
#walletbtn b{color:#7cd992}
#walletbtn.bump{animation:wbump .5s cubic-bezier(.3,1.6,.5,1)}
@keyframes wbump{0%{transform:scale(1)}40%{transform:scale(1.18)}100%{transform:scale(1)}}
#wallet{position:fixed;inset:2.6vmin;border-radius:4.6vmin;background:#14161c;border:2px solid #3a3e4a;display:none;z-index:35;box-shadow:0 4vmin 9vmin rgba(0,0,0,.6);overflow:hidden}
#wallet.on{display:flex;animation:flip .45s cubic-bezier(.3,1.3,.5,1) both}
#wallet .wl{width:34%;padding:3vmin;display:flex;flex-direction:column;gap:1.4vmin;background:#1b1e26;border-right:1px solid #2c2f37}
#wallet .wl .k{font-size:3.2vmin;color:var(--muted);letter-spacing:.08em}
#wallet .wl .cash{font-size:11vmin;line-height:.9;color:#7cd992}
#wallet .wl .sub{font-size:3.4vmin;color:#b9b6ad}
#wallet .wl .purse svg{width:100%;height:26vmin;display:block}
#wallet .wr{flex:1;display:flex;flex-direction:column;min-width:0}
#wallet .tabs{display:flex;gap:1.2vmin;padding:2.4vmin 3vmin 1.4vmin;align-items:center}
#wallet .tabs button{font-size:4.2vmin;padding:1vmin 3vmin;border-radius:99px;background:#22252d;color:#b9b6ad}
#wallet .tabs button.on{background:var(--gold);color:#2a1d00}
#wallet .tabs .x{margin-left:auto;width:9vmin;height:9vmin;border-radius:50%;background:#22252d;display:flex;align-items:center;justify-content:center}
#wallet .tabs .x svg{width:4.4vmin;height:4.4vmin}
#wallet .body{flex:1;overflow-y:auto;padding:0 3vmin 3vmin;touch-action:pan-y;overscroll-behavior:contain;-webkit-overflow-scrolling:touch}
#wallet .body *{touch-action:pan-y}
#wallet.shop .wl{width:46%}
#wallet .wl .view{display:none}
#wallet.shop .wl .view{display:block}
#wallet.shop .wl .purse,#wallet.shop .wl #wbanked{display:none}
#wallet.shop .wl .cash{font-size:8vmin}
.uteview{position:relative;width:100%;aspect-ratio:480/300;border-radius:3vmin;overflow:hidden;background:#1b1e26}
.uteview img,.uteview svg,.uteview canvas{width:100%;height:100%;display:block;object-fit:contain}
.uteview .vimg{position:absolute;inset:0}
.uteview .tag:empty{display:none}
.uteview .tag{position:absolute;left:2vmin;bottom:1.6vmin;font-size:3.2vmin;color:#ffd23f;background:rgba(20,22,28,.8);padding:.6vmin 2vmin;border-radius:99px}
.uteview .flash{position:absolute;inset:0;background:radial-gradient(circle,rgba(255,236,170,.9),rgba(255,210,63,0) 70%);opacity:0;pointer-events:none}
.uteview .flash.go{animation:uflash .7s ease-out}
.uteview .stamp{position:absolute;left:50%;top:44%;transform:translate(-50%,-50%) rotate(-8deg);font-size:8vmin;color:#ffd23f;border:.8vmin solid #ffd23f;border-radius:2vmin;padding:.4vmin 3vmin;background:rgba(20,22,28,.55);opacity:0;pointer-events:none;letter-spacing:.06em}
.uteview .stamp.go{animation:ustamp 1.8s cubic-bezier(.2,1.4,.4,1) both}
@keyframes uflash{0%{opacity:1}100%{opacity:0}}
@keyframes ustamp{0%{opacity:0;transform:translate(-50%,-50%) rotate(-8deg) scale(2.4)}18%{opacity:1;transform:translate(-50%,-50%) rotate(-8deg) scale(1)}80%{opacity:1}100%{opacity:0;transform:translate(-50%,-50%) rotate(-8deg) scale(1)}}
#wallet .garage svg{width:100%;height:auto;max-height:44vmin;display:block}
#wallet .garage .n{font-size:5.4vmin}
#wallet .garage .kitl{font-size:3.2vmin;color:#b9b6ad;margin-top:1vmin}
#wallet .items{display:grid;grid-template-columns:1fr 1fr;gap:1.6vmin}
#wallet .it{background:#1f222a;border:2px solid #2c2f37;border-radius:2.6vmin;padding:2vmin 2.4vmin;text-align:left;display:flex;flex-direction:column;gap:.6vmin}
#wallet .it .n{font-size:4.2vmin}
#wallet .it .l{font-size:2.9vmin;color:#9a978f}
#wallet .it .pr{font-size:4vmin;color:#7cd992}
#wallet .it.pick{border-color:var(--gold)}
#wallet .it.have{border-color:#9b2525;background:#26191c}
#wallet .it.have .n,#wallet .it.have .l{text-decoration:line-through;text-decoration-color:#ff5a5f;text-decoration-thickness:.5vmin;color:#ff8a7a}
#wallet .it.have .pr{color:#ff5a5f}
#wallet .it.drive .n,#wallet .it.drive .l{text-decoration:none;color:inherit}
#wallet .it.short .pr{color:#ff8a7a}
#wallet .buyrow{display:flex;gap:2vmin;align-items:center;padding:1.6vmin 3vmin 2.4vmin;border-top:1px solid #2c2f37}
#wallet .buyrow .note{flex:1;font-size:3.4vmin;color:#b9b6ad}
</style>
</head>
<body>
<canvas id="fx"></canvas>
<div id="edge"></div>
<div id="toast" class="hd"></div>

<div id="play" class="screen">
  <button class="pausebtn" aria-label="Pause"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round"><path d="M9 5v14M15 5v14"/></svg></button>
  <div id="zone"><div class="lbl">Stick</div><div id="base"><div id="wedge"></div><div class="call" id="call0"></div><div class="call" id="call1"></div><div class="call" id="call2"></div><div class="call" id="call3"></div><div id="knob"></div></div></div>
  <div id="lookpad"><div class="lbl">Drag here to look round</div><div id="ldot"></div></div>
  <button id="rback" aria-label="Hold to go back to work"><div class="fill"></div><span>HOLD · BACK TO WORK</span></button>
  <div id="dash">
    <button class="dc" id="dd" aria-label="Change drive"><b>2H</b><small>TAP: DRIVE</small></button>
    <button class="dc" id="dl" aria-label="Rear locker"><b>LOCK</b><small>TAP: REAR DIFF</small></button>
    <button class="dc" id="dp" aria-label="Hold to let the tyres down or pump them up"><div class="fill"></div><b>38 PSI</b><small>HOLD: AIR DOWN</small></button>
  </div>
  <div id="pedals">
    <div class="pedal" id="brake"><div class="pf"></div><b>BRAKE/<wbr>REVERSE</b><small>HOLD AT A STOP TO BACK UP</small></div>
    <div class="pedal" id="gas"><div class="pf"></div><b>GAS</b><small>SLIDE UP = MORE</small></div>
  </div>
  <div class="pedal" id="speed"><div class="pf"></div><div class="whip"><span>HOSE WHIPS</span></div><b>SPEED</b><small>SLIDE UP = FASTER</small></div>
  <div id="climbp"><div id="dialbox"><svg id="dial" viewBox="0 0 100 100"></svg><div id="dialv" class="hd"></div></div>
    <div id="tagg"><div class="row"><span class="hd" id="tagn">LINE 1</span><span class="hd" id="tagw">SLACK</span></div>
      <div id="tagtrack"><i class="s"></i><i class="w"></i><i class="t"></i><b id="tagbar"></b></div>
      <div id="tagleft"></div></div></div>
  <div id="ticket">
    <button id="thead" aria-label="Your job, tap to swap">
      <svg class="hat" id="thhat" viewBox="0 0 24 20"><path d="M1 16h22v2H1z M3.5 16v-3a8.5 8.5 0 0 1 17 0v3z" fill="currentColor"/></svg>
      <span class="tt hd"><span class="k" id="tk">YOUR JOB</span><span class="n" id="tn">…</span></span>
      <span class="sw hd" id="tsw"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><path d="M7 4L3 8l4 4"/><path d="M3 8h14"/><path d="M17 20l4-4-4-4"/><path d="M21 16H7"/></svg>SWAP</span>
    </button>
    <div id="goal"></div>
    <div id="smoko"><div class="h"></div><div class="row"></div></div>
    <div id="gauge"><svg viewBox="0 0 100 56"><path d="M8 50 A42 42 0 0 1 92 50" fill="none" stroke="#1a1d24" stroke-width="9"/><path id="g1" fill="none" stroke-width="9"/><path id="g2" fill="none" stroke-width="9"/><path id="g3" fill="none" stroke-width="9"/><line id="needle" x1="50" y1="50" x2="50" y2="12" stroke="#1b1a17" stroke-width="3.4" stroke-linecap="round"/><circle cx="50" cy="50" r="5" fill="#1b1a17"/></svg><div class="read hd" id="gread">STEADY</div></div>
    <div id="docket"></div>
    <div id="steps"></div>
    <div id="tfoot"></div>
  </div>
  <div id="helping"><b></b><span></span></div>
  <div id="pad">
    <div class="btn" id="Y"><div class="ring"></div><div class="face"><div class="wet"></div><span>Y</span></div><div class="verb"><i></i><b></b></div></div>
    <div class="btn" id="B"><div class="ring"></div><div class="face"><div class="wet"></div><span>B</span></div><div class="verb"><i></i><b></b></div></div>
    <div class="btn" id="X"><div class="ring"></div><div class="face"><div class="wet"></div><span>X</span></div><div class="verb"><i></i><b></b></div></div>
    <div class="btn" id="A"><div class="ring"></div><div class="face"><div class="wet"></div><span>A</span></div><div class="verb"><i></i><b></b></div></div>
    <div id="mpad"><canvas id="mcv"></canvas><div class="lbl" id="mlbl"></div></div>
    <button id="mswap">USE A INSTEAD</button>
  </div>
  <div id="swap">
    <div class="top"><div class="t hd">Swap to a free job</div><button class="x" id="swapx" aria-label="Close"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round"><path d="M6 6l12 12M18 6L6 18"/></svg></button></div>
    <div id="jobs"></div>
    <div class="bottom"><div class="note" id="swapnote">Tap a job a bot's doing, then hold to swap. Your chibi stands still while this is open.</div><button class="holdbtn" id="swapgo" disabled><div class="fill"></div><span>HOLD TO SWAP</span></button></div>
  </div>
</div>

<div id="towerbar" style="display:none;position:fixed;left:50%;top:2.5vmin;transform:translateX(-50%);z-index:30;background:#15171d;border:0.5vmin solid #ffd23f;border-radius:99px;padding:1.6vmin 5vmin;text-align:center;pointer-events:none">
  <div class="hd" style="font-size:3.6vmin;color:#b9b6ad">PICK A TOWER ON THE TV</div>
  <div class="hd" id="towername" style="font-size:6.5vmin;color:#ffd23f">…</div>
  <div class="hd" style="font-size:3.4vmin;color:#f4f2ec">STICK ◀ ▶ TO FAN · A TO PLAY THE CARD</div>
</div>
<div id="lobby" class="screen">
  <div class="row"><div class="pdisc" id="lp">P?</div><div class="t hd">Take a seat</div><div class="sub" id="lsub"></div></div>
  <div id="ljobs"></div>
  <div class="row">
    <div class="charpick"><button id="cprev" aria-label="Previous character" class="hd">&lt;</button><span class="hd" id="cname">…</span><button id="cnext" aria-label="Next character" class="hd">&gt;</button></div>
    <button class="newbie" id="newbie">First time on the tools?<b>FULL HELP: OFF</b></button>
    <div class="sub" style="flex-grow:1">Tap a seat in a trade, then hold LOCK IN. Greyed seats belong to another player.</div>
    <button class="holdbtn" id="lockgo"><div class="fill"></div><span>HOLD TO LOCK IN</span></button>
  </div>
</div>

<div id="locked" class="screen">
  <div class="left">
    <svg id="lhat" viewBox="0 0 24 20"><path d="M1 16h22v2H1z M3.5 16v-3a8.5 8.5 0 0 1 17 0v3z" fill="currentColor"/></svg>
    <div class="k hd" id="lk">P? · LOCKED IN</div>
    <div class="n hd" id="ln">…</div>
    <button class="holdbtn" id="unlock" style="min-width:0;font-size:3.6vmin;padding:1.6vmin 4vmin;background:#1a1c23"><span>Change job</span></button>
    <div class="sub" id="lnew" style="font-size:3.2vmin;color:#f5b700;display:none">Full help on: the game shows you each step</div>
  </div>
  <div class="right">
    <div class="hd" style="font-size:5vmin;color:#b9b6ad">Today's crew</div>
    <div id="crewlist"></div>
    <button class="holdbtn" id="startgo" style="display:none;background:#f5b700;color:#1a1300"><div class="fill"></div><span>HOLD TO START</span></button>
    <div class="row"><div id="count" class="hd"></div><div class="sub" id="cnote" style="font-size:3.4vmin;color:#b9b6ad">Waiting for the rest of the crew to lock in. Once you're on site you can swap to any job a bot is doing.</div></div>
  </div>
</div>

<div id="sign" class="screen">
  <div class="side">
    <div class="k hd" id="sgk">TOP-OUT · LEVEL 11</div>
    <div class="t hd">Sign the slab</div>
    <div class="s" id="sgs">Draw your initials, a hand, anything. It goes in the roof of Riverlight.</div>
    <div class="left hd" id="sgleft"></div>
    <div class="row"><button id="sgclr">CLEAR</button><button class="go" id="sgok">PRESS IT IN</button></div>
  </div>
  <canvas id="slab"></canvas>
</div>
<div id="joined"><div class="big" id="jbig">P?</div><div><div class="k hd" id="jk">You're on the crew</div><div class="t hd" id="jt">You are Player ?</div><div class="s">Look for your tag on the TV. Everyone scans the same code; the next phone gets the next number.</div><div id="pdots"></div></div></div>
<button id="walletbtn" aria-label="Your wallet"><svg viewBox="0 0 30 24"><rect x="1" y="4" width="28" height="18" rx="3" fill="#6b4a32"/><rect x="3" y="1" width="20" height="8" rx="1" fill="#3fae5a"/><rect x="1" y="7" width="28" height="15" rx="3" fill="#8a6142"/><circle cx="23" cy="14.5" r="2.4" fill="#e9c46a"/></svg><b class="hd" id="wbal">$0</b></button>
<div id="wallet">
  <div class="wl">
    <div class="k hd" id="wwho">WALLET</div>
    <div class="cash hd" id="wcash">$0</div>
    <div class="sub" id="wpour"></div>
    <div class="purse" id="wpurse"></div>
    <div class="view" id="wview"><div class="uteview"><div class="vimg"></div><div class="tag hd"></div><div class="flash"></div><div class="stamp hd"></div></div></div>
    <div class="sub" id="wbanked"></div>
  </div>
  <div class="wr">
    <div class="tabs"><button data-tab="garage" class="hd on">Your ute</button><button data-tab="utes" class="hd">Utes</button><button data-tab="4x4" class="hd">4x4</button><button data-tab="camping" class="hd">Camping</button><button class="x" id="wx" aria-label="Close"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round"><path d="M6 6l12 12M18 6L6 18"/></svg></button></div>
    <div class="body" id="wbody"></div>
    <div class="buyrow"><div class="note" id="wnote">Every job you do pays into this wallet. It's kept for next time, under your crew name.</div><button class="holdbtn" id="wbuy" disabled><div class="fill"></div><span>HOLD TO BUY</span></button></div>
  </div>
</div>
<div id="ghost"><div></div></div>
<div id="rotate">Turn your phone sideways<br><small style="color:#9a978f">the controller works in landscape</small></div>
<div id="gate"><b>POUR DECISIONS</b><span class="go"><span class="first">TAP TO JOIN THE CREW</span><span class="again">TAP TO CARRY ON</span></span><div id="ios"><b>Full screen on iPhone:</b> tap Share, then <b>Add to Home Screen</b>, and open Pour Decisions from your home screen.</div></div>
<button id="fs" aria-label="Full screen"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"><path d="M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5"/></svg></button>
<div id="status">connecting…</div>
<script>
const PORT = __WS_PORT__;
const $ = (id) => document.getElementById(id);
const HAT = '<svg viewBox="0 0 24 20"><path d="M1 16h22v2H1z M3.5 16v-3a8.5 8.5 0 0 1 17 0v3z" fill="currentColor"/></svg>';
// The job icons, as on the TV's hats: the hat in currentColor, the icon on
// the front of the dome (on a dark badge when the hat's in the job colour)
const ICONS = __ICONS__;
const HAT_PATH = '<path d="M1 16h22v2H1z M3.5 16v-3a8.5 8.5 0 0 1 17 0v3z" fill="currentColor"/>';
// (each hat its own mask id: a mask inside a hidden screen draws nothing, so
// two hats can't share one)
let maskN = 0;
function hatInner(role, col, badge) {
  if (!ICONS[role]) return HAT_PATH;
  const id = 'ic' + (++maskN);
  return '<defs><mask id="' + id + '" maskContentUnits="userSpaceOnUse"><image href="' + ICONS[role] + '" x="6.7" y="5.5" width="10.6" height="10.6"/></mask></defs>' + HAT_PATH +
    (badge ? '<circle cx="12" cy="10.8" r="6.2" fill="#0f1b2d"/>' : '') + '<rect x="6.7" y="5.5" width="10.6" height="10.6" fill="' + col + '" mask="url(#' + id + ')"/>';
}
function hat(role, col, badge) { return '<svg viewBox="0 0 24 20">' + hatInner(role, col, badge) + '</svg>'; }
const PIN = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linejoin="round"><path d="M12 22s7-7.2 7-12.5A7 7 0 0 0 5 9.5C5 14.8 12 22 12 22z"/><circle cx="12" cy="9.5" r="2.6"/></svg>';
const LOCK = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" style="width:4vmin;height:4vmin"><rect x="5" y="11" width="14" height="9" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/></svg>';
// The Site Kit's buttons and buzzes: the same numbers as the TV
const KEY = {A: ['#3fe0c5', '#04281f'], B: ['#ff5a5f', '#2b0606'], X: ['#9b6bff', '#1b0d3a'], Y: ['#ffc23d', '#2a1d00'], stick: ['#3a3d47', '#ffffff']};
const BUZZ = {press: 12, turn: [30, 60, 30], gold: 15, missed: 120, alarm: [90, 60, 90], done: [10, 40, 10]};
const P_COL = ['3d8bff', 'ff4f6d', 'ff8a3d', '7cd992', 'c49bff', '2fd3e8'];
let token = null;
try { token = localStorage.getItem('pd_token'); } catch (e) {}
if (!token) { token = Math.random().toString(36).slice(2, 10); try { localStorage.setItem('pd_token', token); } catch (e) {} }
// The room code off the TV: in the QR's address, else the one this phone
// used last (so a home-screen copy keeps working), else it asks
let room = new URLSearchParams(location.search).get('k');
if (room) { try { localStorage.setItem('pd_room', room); } catch (e) {} }
else { try { room = localStorage.getItem('pd_room'); } catch (e) {} }
let full = false, asked = 0;
function askCode() {
  if (Date.now() - asked < 3000) return;
  asked = Date.now();
  const got = window.prompt('Type the 4-digit room code from the TV (under the QR code)', '');
  if (got) { room = got.split('').filter(ch => ch >= '0' && ch <= '9').join('').slice(0, 4); try { localStorage.setItem('pd_room', room); } catch (e) {} }
}
let learner = false;
let ws = null, ready = false, me = {p: 0, pc: '3d8bff'}, screen = '', roster = [], card = null, now = {i: -1}, picked = '', locked = false, nudge = 0;
const status = $('status');
function esc(t) { return String(t).replace(/[&<>]/g, (ch) => ({'&': '&amp;', '<': '&lt;', '>': '&gt;'})[ch]); }
function send(t) { if (ready) ws.send(t); }
let haptics = true;
// iPhones: Safari never lets a page vibrate, but iOS 18+ gives a light tap when an
// on/off switch flips. A hidden one, flipped once per pulse, stands in for the buzz
// (it may only tap while a thumb's on the screen; anything older just stays quiet).
let iosTick = null;
function iosTap() {
  if (!iosTick) {
    const l = document.createElement('label'), i = document.createElement('input');
    i.type = 'checkbox'; i.setAttribute('switch', '');
    l.style.cssText = 'position:fixed;left:-99px;top:0;width:1px;height:1px;opacity:0;pointer-events:none';
    l.appendChild(i); document.body.appendChild(l); iosTick = l;
  }
  try { iosTick.click(); } catch (e) {}
}
function buzz(p) {
  if (!haptics) return;
  if (navigator.vibrate) { try { navigator.vibrate(p); } catch (e) {} return; }
  // (a pattern [on, off, on, ...]: one tap per "on")
  const ps = Array.isArray(p) ? p : [p];
  let t = 0;
  for (let k = 0; k < ps.length; k += 2) { if (t === 0) iosTap(); else setTimeout(iosTap, t); t += (ps[k] || 0) + (ps[k + 1] || 0); }
}
function connect() {
  ws = new WebSocket('ws://' + location.hostname + ':' + PORT);
  ws.onopen = () => { ready = true; ws.send('hello ' + token + ' ' + (room || '')); ws.send('g pads crane 1'); status.textContent = ''; };
  ws.onclose = () => { ready = false; if (!full) status.textContent = 'reconnecting…'; setTimeout(connect, full ? 5000 : 1000); };
  ws.onmessage = (ev) => {
    const d = ev.data;
    if (d.startsWith('u ')) { onUteFrame(d); return; }
    if (d.startsWith('U ')) { onUteSet(d.split(' ')); return; }
    if (d.startsWith('J ')) { try { onJson(JSON.parse(d.slice(2))); } catch (e) {} return; }
    const m = d.split(' ');
    if (m[0] === 'p') { full = false; onPlayer(parseInt(m[1]), m[2]); }
    else if (m[0] === 'v') buzz((m[1] || '30').split(',').map(Number));
    else if (m[0] === 'full') { full = true; status.textContent = 'the crew is full (6 players): watch, or wait for a spot'; }
    else if (m[0] === 'code') { status.textContent = 'wrong room code: check the TV'; askCode(); }
    else if (m[0] === 't') { token = m[1]; try { localStorage.setItem('pd_token', token); } catch (e) {} }
    else if (m[0] === 'c') onCues(m[1] || '');
  };
}
function onPlayer(p, col) {
  const first = me.p !== p;
  me.p = p; me.pc = col;
  document.documentElement.style.setProperty('--me', '#' + col);
  if (first) showJoined();
}
function showJoined() {
  $('jbig').textContent = 'P' + me.p; $('jbig').style.background = '#' + me.pc;
  $('jk').style.color = '#' + me.pc; $('jt').textContent = 'You are Player ' + me.p;
  $('pdots').innerHTML = P_COL.map((c, i) => {
    const on = roster.some(r => r.p === i + 1) || i + 1 === me.p;
    return '<div style="' + (on ? 'background:#' + c + ';border:0' : '') + (i + 1 === me.p ? ';outline:3px solid #fff;outline-offset:2px' : '') + '">' + (on ? '' : '') + 'P' + (i + 1) + '</div>';
  }).join('');
  $('joined').classList.add('on'); buzz(BUZZ.done);
  setTimeout(() => $('joined').classList.remove('on'), 1800);
}
function onJson(j) {
  if (j.t === 'state') {
    me.name = j.name;
    if (j.s !== screen) { screen = j.s; showScreen(); }
    $('cname').textContent = j.name || '';
    if (j.s === 'sign') { $('sgleft').textContent = j.done ? 'Pressed in. Nice.' : (j.left + ' s left'); signDone = !!j.done; $('slab').classList.toggle('done', signDone); $('sgok').disabled = signDone; $('sgclr').disabled = signDone; }
    if (j.s === 'tower') { $('towername').textContent = j.flying ? ('FLYING TO ' + j.tower) : j.tower; }
    if (j.s === 'lobby') { learner = !!j.new; $('newbie').classList.toggle('on', learner); $('newbie').querySelector('b').textContent = learner ? 'FULL HELP: ON' : 'FULL HELP: OFF'; $('lnew').style.display = learner ? 'block' : 'none'; }
    if (j.s === 'lobby') { if (!!j.locked !== locked) { locked = !!j.locked; showScreen(); if (locked) buzz(BUZZ.done); } setCount(j.count, !!j.first); }
  } else if (j.t === 'roster') { roster = j.r; drawLobby(); drawSwap(); }
  else if (j.t === 'card') { card = j; drawTicket(); drawLobby(); }
  else if (j.t === 'now') { now = j; document.body.classList.toggle('boomsp', !!j.boom); drawSteps(); moveAsk(); heardNow(); }
  else if (j.t === 'gauge') drawGauge(j);
  else if (j.t === 'docket') drawDocket(j);
  else if (j.t === 'nudge') { setNudge(j.lvl); setSpray(j); }
  else if (j.t === 'toast') toast(j.msg);
  else if (j.t === 'dog') drawDog(j);
  else if (j.t === 'tagline') drawTagLine(j);
  else if (j.t === 'smoko') drawSmoko(j);
  else if (j.t === 'wallet') onWallet(j);
  else if (j.t === 'shop') { shop = j; if (walletOpen) drawWallet(); }
  else if (j.t === 'bought') onBought(j);
  else if (j.t === 'roam') onRoam(j);
}
// Climb-day smoko: tap your order till the screeder's bought the lot
function drawSmoko(j) {
  const el = $('smoko');
  el.classList.toggle('on', !!j.on);
  if (!j.on) return;
  el.classList.toggle('lock', !!j.lock);
  el.querySelector('.h').innerHTML = '<b>SMOKO</b> ' + (!j.lock ? 'tap your order' : (j.st === 'got it' ? 'got it, enjoy' : 'on its way up'));
  el.querySelector('.row').innerHTML = j.menu.map(m => '<button data-id="' + m[0] + '" class="' + (m[0] === j.pick ? 'on' : '') + '">' + m[1] + '<br>$' + m[2] + '</button>').join('');
}
// The dogman: each crane call sits round the stick the way you push for it
let dogLit = '';
function drawDog(j) {
  drawDial(j);
  const z = $('zone');
  z.classList.toggle('dog', !!j.on);
  z.querySelector('.lbl').textContent = j.on ? 'Let go = STOP' : 'Stick';
  if (!j.on) { dogLit = ''; return; }
  j.c.forEach((c, i) => {
    const el = $('call' + i), a = c[1] * Math.PI / 180, r = 25;
    el.textContent = c[0].replace(' ', '\\n');
    el.style.transform = 'translate(calc(-50% + ' + (Math.cos(a) * r).toFixed(1) + 'vmin), calc(-50% + ' + (Math.sin(a) * r).toFixed(1) + 'vmin))';
    el.classList.toggle('lit', c[0] === j.lit);
  });
  if (j.lit && j.lit !== dogLit) buzz(BUZZ.press);
  dogLit = j.lit || '';
}
// Climb days: the dogman's landing seen from above (spots, and the load's legs
// where they are now), and a tag hand's line gauge. Over the top of the ticket.
const LEG_COL = ['#ff3b2f', '#ff8c1a', '#ffd23f', '#7cd992'];   // far, nearer, close, on its spot
function drawDial(j) {
  const p = $('climbp'), d = $('dial');
  const on = !!j.on && !!j.legs;
  p.classList.toggle('on', on || p.classList.contains('tag'));
  d.style.display = on ? 'block' : 'none';
  $('dialv').style.display = on ? 'block' : 'none';
  if (!on) return;
  const k = 26; // px per metre in the 100 x 100 view
  let h = '<rect x="0" y="0" width="100" height="100" rx="8" fill="#1a1d24"/>';
  j.spots.forEach((s, i) => { h += '<circle cx="' + (50 + s[0] * k).toFixed(1) + '" cy="' + (50 + s[1] * k).toFixed(1) + '" r="10" fill="none" stroke="#5a6170" stroke-width="2.5"/><text x="' + (50 + s[0] * k).toFixed(1) + '" y="' + (53.5 + s[1] * k).toFixed(1) + '" font-size="10" text-anchor="middle" fill="#9aa3ae">' + (i + 1) + '</text>'; });
  j.legs.forEach((l) => {
    const x = Math.max(4, Math.min(96, 50 + l[0] * k)), y = Math.max(4, Math.min(96, 50 + l[1] * k));
    h += '<circle cx="' + x.toFixed(1) + '" cy="' + y.toFixed(1) + '" r="6" fill="' + LEG_COL[l[3]] + '" opacity="0.9"/><text x="' + x.toFixed(1) + '" y="' + (y + 2.6).toFixed(1) + '" font-size="7" text-anchor="middle" fill="#1d1a14">' + l[2] + '</text>';
  });
  d.innerHTML = h;
  $('dialv').textContent = j.v > 0 ? 'HOIST' : (j.v < 0 ? 'LOWER' : '');
}
function drawTagLine(j) {
  const p = $('climbp');
  p.classList.toggle('tag', !!j.on);
  p.classList.toggle('on', !!j.on || $('dial').style.display === 'block');
  $('tagg').style.display = j.on ? 'block' : 'none';
  if (!j.on) return;
  $('tagn').textContent = 'LINE ' + j.n;
  const w = $('tagw');
  w.textContent = j.word;
  w.style.color = j.word === 'TOO TIGHT' ? '#ff3b2f' : (j.word === 'WORKING' ? '#7cd992' : '#b9b6ad');
  $('tagbar').style.left = (Math.round(j.f * 100)) + '%';
  $('tagleft').textContent = j.left + ' m of line left' + (j.slack > 0.3 ? ' · ' + j.slack.toFixed(1) + ' m slack' : '');
}
function showScreen() {
  const lobby = screen === 'lobby';
  const sign = screen === 'sign';
  $('lobby').classList.toggle('on', lobby && !locked);
  $('locked').classList.toggle('on', lobby && locked);
  $('play').classList.toggle('on', !lobby && !sign);
  $('sign').classList.toggle('on', sign);
  $('towerbar').style.display = screen === 'tower' ? 'block' : 'none';
  document.body.classList.toggle('roam', screen === 'roam');
  if (screen !== 'roam') { endLook(); onRoam({m: ''}); }
  if (sign) startSign();
  if (!lobby) closeSwap();
  showWalletBtn();
  drawTicket();
}
let toastT = null;
function toast(msg) { const t = $('toast'); t.textContent = msg; t.classList.add('on'); clearTimeout(toastT); toastT = setTimeout(() => t.classList.remove('on'), 2200); buzz(BUZZ.missed); }
// ---------------------------------------------------------------- the ticket
function chip(k) { const c = KEY[k] || KEY.stick; return '<span class="k" style="background:' + c[0] + ';color:' + c[1] + '">' + (k === 'stick' ? 'STICK' : k) + '</span>'; }
function mine() { return roster.find(r => r.p === me.p); }
function drawTicket() {
  if (!card) return;
  const col = '#' + card.col;
  document.documentElement.style.setProperty('--job', col);
  if ($('thhat').dataset.role !== (card.icon || card.role)) { $('thhat').dataset.role = card.icon || card.role; $('thhat').innerHTML = hatInner(card.icon || card.role, col, false); }
  const t = $('ticket');
  let name = card.name, goal = card.goal, foot = '';
  t.classList.toggle('pump', card.role === 'pump' && screen === 'play' && !now.climb);
  if (screen === 'site') { $('tk').textContent = 'P' + me.p + ' · NEXT UP'; name = 'Pick the floor'; goal = 'Anyone picks the floor on the TV: stick up or down, A to pour, B back to the crew.'; }
  else if (screen === 'roam') { $('tk').textContent = 'P' + me.p + ' · KNOCKED OFF'; name = 'Off the clock'; goal = 'Stick to walk, drag the right side to look round. In a ute: steer with the stick, GAS and BRAKE pedals, and the dash for 2H, 4H, 4L, the locker and the tyres.'; }
  else if (screen === 'pause') { $('tk').textContent = 'P' + me.p + ' · SMOKO'; name = 'Paused'; goal = 'Steer the menu on the TV: stick up and down, A to choose, B to get back to work.'; }
  else {
    // (the trade goes up on the small line, so the job itself fits: "Concreter · P..." was cut off, critics 28 Dec)
    let trade = '';
    const cut = String(name || '').indexOf(' · ');
    if (cut > 0) { trade = ' · ' + name.slice(0, cut).toUpperCase(); name = name.slice(cut + 3); }
    $('tk').textContent = 'P' + me.p + ' · YOUR JOB' + trade; foot = (card.watch ? '<b>Watch for:</b> ' + esc(card.watch) + ' ' : '') + esc(card.climb || ''); }
  $('tn').textContent = name;
  $('goal').textContent = goal;
  $('tfoot').innerHTML = foot;
  $('tsw').style.display = screen === 'play' ? 'flex' : 'none';
  drawSteps();
}
let lastStep = -1, lastGo = '';
function drawSteps() {
  if (!card) return;
  const el = $('steps');
  if (screen !== 'play') { el.innerHTML = ''; return; }
  const steps = now.climb && card.climbsteps.length ? card.climbsteps : card.steps;
  const pump = $('ticket').classList.contains('pump');
  let html = '';
  // never say the same step twice: a ticket line that matches the live step is left out
  const same = (a, b) => String(a || '').trim().toLowerCase() === String(b || '').trim().toLowerCase();
  steps.forEach((s, i) => {
    const on = i === now.i;
    if (pump && now.i >= 0 && !on && i !== now.i + 1) return;
    if (now.i < 0 && now.verb && same(s[1], now.verb)) return;
    html += '<div class="st' + (on ? ' now' : '') + (s[2] ? ' past' : '') + '">' + chip(s[0]) + '<span>' + esc(s[1]) + (on && now.verb && !same(s[1], now.verb) ? '<span class="v">Now: ' + esc(now.verb) + '</span>' : '') + '</span></div>';
  });
  if (now.i < 0 && now.verb) html = '<div class="st now' + (now.arrow || (now.move && !simpleA) ? ' arw' : '') + '">' + (now.arrow ? '<b>' + now.arrow + '</b>' : (now.move && !simpleA ? '<b>◎</b>' : chip(now.btn || 'A'))) + '<span>' + esc(now.verb) + (now.read ? '<i class="rd">' + esc(now.read) + '</i>' : '') + '</span></div>' + (pump ? '' : html);
  else if (now.read) html = '<div class="st now"><i class="rd">' + esc(now.read) + '</i></div>' + html;
  // Nothing to press yet, but the job wants you somewhere: say where
  if (now.go) html = '<div class="st go">' + PIN + '<span>' + esc(now.go) + '</span></div>' + html;
  // The toolbox talk's up on the TV: hold A here to start, the same as there
  if (now.brief >= 0) html = '<div class="st now brief"><div style="display:flex;gap:1.8vmin;align-items:center">' + chip('A') + '<span>Hold A to start the pour</span></div><div class="bar"><i style="width:' + Math.round(now.brief * 100) + '%"></i></div><span class="v" style="color:#5f5a4c">Toolbox talk on the TV. Anyone holding A starts it.</span></div>';
  el.innerHTML = html;
  if (now.go && now.go !== lastGo && (!now.climb || now.go.startsWith('YOUR TURN'))) buzz(BUZZ.turn);
  lastGo = now.go || '';
  if (now.i !== lastStep && now.i >= 0) buzz(BUZZ.press);
  lastStep = now.i;
}
// The pump gauge, the same dial and bands as the TV (green, amber, red)
(function () {
  const arc = (a0, a1) => { const p = (a) => [50 - 42 * Math.cos(a), 50 - 42 * Math.sin(a)]; const s = p(a0), e = p(a1); return 'M' + s[0] + ' ' + s[1] + ' A42 42 0 0 1 ' + e[0] + ' ' + e[1]; };
  const M = 250, f = (b) => Math.PI * b / M;
  $('g1').setAttribute('d', arc(f(0), f(120))); $('g1').setAttribute('stroke', '#4fb36b');
  $('g2').setAttribute('d', arc(f(120), f(180))); $('g2').setAttribute('stroke', '#f2b51f');
  $('g3').setAttribute('d', arc(f(180), f(250))); $('g3').setAttribute('stroke', '#ff3b2f');
})();
// The truck hand's docket: the order against what came on the truck, the
// load's age, the water held back and, once tested, the slump against spec
function drawDocket(d) {
  const el = $('docket');
  el.classList.toggle('on', !!d.on);
  if (!d.on) { el.innerHTML = ''; return; }
  const row = (i) => '<tr><td class="l">' + ['STRENGTH', 'STONE', 'SITE'][i] + '</td><td>' + esc(d.order[i]) + '</td><td' + (d.bad[i] ? ' class="bad"' : '') + '>' + esc(d.docket[i]) + '</td></tr>';
  const ac = d.old ? 'old' : (d.age > d.max - 12 ? 'warn' : '');
  let h = '<div class="dh hd"><span>DOCKET</span><span class="age ' + ac + '">' + d.age + ' MIN</span></div>';
  h += '<table><tr><td class="l"></td><td class="l">ORDERED</td><td class="l">ON THE TRUCK</td></tr>' + row(0) + row(1) + row(2) + '</table>';
  h += '<div class="sl">' + (d.slump >= 0 ? 'Slump <b>' + d.slump + ' mm</b> · spec ' + d.spec[0] + '-' + d.spec[1] : 'Slump: test it · spec ' + d.spec[0] + '-' + d.spec[1] + ' mm') + '</div>';
  h += '<div class="sl">' + (d.watered ? 'Water held back: all in' : 'Water held back: ' + d.water + ' L/m³') + ' · max ' + d.max + ' min</div>';
  el.innerHTML = h;
}
let wasSpike = false;
function drawGauge(g) {
  const v = Math.max(0, Math.min(1, g.bar / 250));
  $('needle').style.transform = 'rotate(' + (-90 + 180 * v) + 'deg)';
  const r = $('gread');
  r.textContent = g.spike ? 'SPIKE: KILL IT' : (g.tripped ? 'OFF · RESTART' : (g.warn ? 'WATCH IT…' : g.bar + ' bar'));
  r.style.color = g.spike ? '#ff3b2f' : (g.tripped ? '#b17a00' : (g.warn ? '#b17a00' : '#2a7a3e'));
  if (g.spike && !wasSpike) buzz(BUZZ.alarm);
  wasSpike = g.spike;
}
// ---------------------------------------------------------------- nudges
function setNudge(l) {
  if (l === nudge) return;
  if (l >= 1 && nudge < 1) buzz(BUZZ.turn);
  nudge = l;
  $('edge').classList.toggle('on', l >= 1 && screen === 'play');
  $('helping').classList.toggle('on', l >= 3);
  placeGhost();
}
// The leading hand covering: his spray on the phone too, bleeped
const SPRAY = ['OI! WAKE UP, YA #@%&!', 'WHAT THE $#!@ ARE YA DOIN’?!', 'MOVE YA %&#@ FEET!', 'MY NAN POURS FASTER, YA #@%&!', 'FAIR #%@& DINKUM!'];
let sprayOn = false;
function setSpray(j) {
  const on = j.lvl >= 3;
  if (on && !sprayOn) {
    const h = $('helping');
    h.querySelector('b').textContent = (j.lh || 'MACCA').toUpperCase() + ': ' + SPRAY[Math.floor(Math.random() * SPRAY.length)];
    h.querySelector('span').textContent = j.firm ? 'He’s doing this one. Watch where you go: that’s the job.' : 'He’s doing this step. Press anything to take it back.';
    buzz([60, 40, 60, 40, 120]);
  }
  sprayOn = on;
}
function placeGhost() {
  const g = $('ghost');
  const b = document.querySelector('.btn.cue');
  if (nudge >= 2 && nudge < 3 && b && screen === 'play') {
    const r = b.getBoundingClientRect();
    g.style.left = (r.left + r.width / 2 - g.offsetWidth * 0.3) + 'px'; g.style.top = (r.top + r.height / 2 - g.offsetHeight * 0.25) + 'px';
    g.classList.add('on');
  } else g.classList.remove('on');
}
// ---------------------------------------------------------------- button cues
let anyAlarm = false;
function onCues(s) {
  const want = {};
  s.split(',').forEach(x => { if (x) { const f = x.split(':'); want[f[0]] = {verb: (f[1] || '').replace(/_/g, ' '), p: parseFloat(f[2] || '-1'), urgent: f[3] === '1', gold: parseFloat(f[4] || '0'), alarm: f[5] === '1'}; } });
  let alarm = false;
  ['A', 'B', 'X', 'Y'].forEach(b => {
    const el = $(b), w = want[b];
    el.classList.toggle('cue', !!w);
    el.classList.toggle('urgent', !!(w && w.urgent));
    const wasAlarm = el.classList.contains('alarm');
    el.classList.toggle('alarm', !!(w && w.alarm));
    if (w && w.alarm && !wasAlarm) buzz(BUZZ.alarm);
    alarm = alarm || !!(w && w.alarm);
    el.classList.toggle('hold', !!(w && w.p >= 0));
    // (gold is a spectrum: full sparkle for someone new to the job, fading
    // to a plain gold face, then just the button, as they get good)
    const gl = w ? (w.gold || 0) : 0, g = gl > 0.05;
    if (g && !el.classList.contains('gold')) { if (gl > 0.3) stars(el, Math.round(14 * gl)); if (gl > 0.2) buzz(BUZZ.gold); }
    el.classList.toggle('gold', g);
    el.classList.toggle('faint', g && gl < 0.45);
    el.style.setProperty('--gl', gl.toFixed(2));
    el.dataset.gl = gl.toFixed(2);
    el.style.setProperty('--p', w && w.p >= 0 ? Math.min(1, w.p) : 0);
    el.querySelector('.wet').style.height = (w && w.p >= 0 ? Math.min(1, w.p) * 100 : 0) + '%';
    if (w) el.querySelector('.verb b').textContent = w.verb || b;
    el.querySelector('.verb').style.display = w && w.verb ? 'flex' : 'none';
    if (w && w.p >= 0.99 && !el.dataset.done) { el.dataset.done = '1'; stars(el, 20); buzz(BUZZ.done); }
    if (!w || w.p < 0.5) delete el.dataset.done;
  });
  if (alarm !== anyAlarm) { anyAlarm = alarm; $('edge').classList.toggle('alarm', alarm); }
  placeGhost();
}
// ---------------------------------------------------------------- star sparks
const fx = $('fx'), g = fx.getContext('2d');
let parts = [], dpr = 1;
function resize() { dpr = Math.min(2, window.devicePixelRatio || 1); fx.width = innerWidth * dpr; fx.height = innerHeight * dpr; }
addEventListener('resize', () => { resize(); placeGhost(); }); resize();
function stars(el, n) {
  const r = el.getBoundingClientRect(), cx = r.left + r.width / 2, cy = r.top + r.height / 2;
  for (let i = 0; i < n; i++) {
    const a = Math.random() * Math.PI * 2, sp = 180 + Math.random() * 300;
    parts.push({x: cx + Math.cos(a) * r.width * .45, y: cy + Math.sin(a) * r.width * .45, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp - 80, life: 0, max: .45 + Math.random() * .3, size: 5 + Math.random() * 5, rot: Math.random() * 6});
  }
}
setInterval(() => {
  document.querySelectorAll('.btn.gold').forEach(el => {
    if (Math.random() > parseFloat(el.dataset.gl || '1') * 1.3 - 0.3) return;
    const r = el.getBoundingClientRect(), a = Math.random() * Math.PI * 2;
    parts.push({x: r.left + r.width / 2 + Math.cos(a) * r.width * .55, y: r.top + r.height / 2 + Math.sin(a) * r.width * .55, vx: Math.cos(a) * 50, vy: -70 - Math.random() * 50, life: 0, max: .5, size: 5, rot: 0});
  });
}, 100);
let last = performance.now();
function frame(t) {
  const dt = Math.min(.05, (t - last) / 1000); last = t;
  g.setTransform(dpr, 0, 0, dpr, 0, 0);
  g.clearRect(0, 0, innerWidth, innerHeight);
  parts = parts.filter(q => (q.life += dt) < q.max);
  for (const q of parts) {
    q.vx *= 1 - 3 * dt; q.vy = q.vy * (1 - 3 * dt) + 400 * dt;
    q.x += q.vx * dt; q.y += q.vy * dt; q.rot += dt * 6;
    const k = 1 - q.life / q.max, r = q.size * (.4 + .6 * k);
    g.globalAlpha = k; g.fillStyle = q.c || '#ffd23f';
    g.beginPath();
    if (q.round) g.arc(q.x, q.y, r * .7, 0, Math.PI * 2);
    else for (let i = 0; i < 8; i++) { const a = q.rot + Math.PI / 4 * i, rr = i % 2 ? r * .32 : r; g.lineTo(q.x + Math.cos(a) * rr, q.y + Math.sin(a) * rr); }
    g.closePath(); g.fill();
  }
  g.globalAlpha = 1;
  requestAnimationFrame(frame);
}
requestAnimationFrame(frame);
// ---------------------------------------------------------------- buttons
let bHold = null;   // (B's hold-to-leave timer while a move's up)
['A', 'B', 'X', 'Y'].forEach(b => {
  const el = $(b);
  const down = (e) => {
    e.preventDefault();
    try { el.setPointerCapture(e.pointerId); } catch (err) {}
    if (el.classList.contains('down') || el.classList.contains('holding')) return;
    if (b === 'B' && document.body.classList.contains('mv')) {
      // (a move's up: B only lets go after a short hold)
      el.classList.add('holding'); buzz(BUZZ.press);
      bHold = setTimeout(() => { bHold = null; el.classList.remove('holding'); el.classList.add('down'); if (mkind) send('ml leave'); send('d B'); buzz(BUZZ.done); }, 400);
      return;
    }
    el.classList.remove('boing'); el.classList.add('down');
    send('d ' + b);
    buzz(BUZZ.press);
  };
  const up = () => {
    if (b === 'B' && bHold) { clearTimeout(bHold); bHold = null; el.classList.remove('holding'); if (mkind) { el.classList.remove('nope'); void el.offsetWidth; el.classList.add('nope'); snd('nope'); } return; }
    el.classList.remove('holding');
    if (!el.classList.contains('down')) return;
    el.classList.remove('down');
    void el.offsetWidth; el.classList.add('boing');
    send('u ' + b);
  };
  el.addEventListener('pointerdown', down);
  el.addEventListener('pointerup', up);
  el.addEventListener('pointercancel', up);
  el.addEventListener('lostpointercapture', up);
  el.addEventListener('animationend', (e) => { if (e.animationName === 'boing') el.classList.remove('boing'); });
});
// ---------------------------------------------------------------- the move pad (motion.gd)
// A job that's a real move asks for it here instead of A: STRIKE (tap or flick
// down on the pin once the gold ring has closed) or TWIST (circle your thumb,
// clockwise to do up), STEADY (the poker: hold the pad still), PULL (the
// screed board, the broom: drag down and keep your thumb there) or SWEEP (the
// bull float: swipe up and down) or CLIP (an R-clip: slide it across through the
// pin, then flick down to snap the loop over), PUMP (the jack's handle: swipe up and
// down, a stroke each), PUSH (roll it in: drag up and keep going), STAB (the podger:
// flick up) or SWING (the hammer: hold to draw it back, lift off on gold).
// USE A INSTEAD keeps plain A, which always works.
const RING_MS = 420;
const mpad = $('mpad'), mcv = $('mcv'), mlbl = $('mlbl'), mswap = $('mswap');
const mg = mcv.getContext('2d');
let simpleA = false;
try { simpleA = localStorage.getItem('pd_simple') === '1'; } catch (e) {}
let mkind = '', mdir = 1, lastHit = -1e9, nutAng = 0, twistAcc = 0, twistSent = 0, mptr = null, mang = null, tick = 0;
let mdown = false, my0 = 0, myNow = 0, mmoved = -1e9, mon = false;
let cthread = 0, cx0 = 0, csent = 0, csnap = false, cflip = false, snapAt = -1e9, dug = false, digY = 0, mmovedX = -1e9, pushHold = 0, pushShow = 0, lastVb = '';
// (two thumbs on the pad: PINCH closes a clamp between them, CHAIR holds the mesh with the left and slides with the right)
const tptr = {}; let pinchD0 = 0, pinchK = 0, pinchSent = 0, pinchTick = 0, chairK = 0, chairSent = 0, shoved = false, shoveMin = 0, shoveAt = -1e9;
let clampView = '', povAt = -1e9;
let mmovedY = -1e9, slingLegs = 0, tossAt = -1e9, beepAt = -1e9, liftY = 0, liftT = 0, meshUp = 0;
// (which drawing and words a move gets, from the step's own words: a slump rod, a sling hook...)
function vb() { return ((now && now.verb) || '').toLowerCase(); }
const HOLDS = {steady: 'HOLD STILL', pull: 'PULL BACK', sweep: 'FLOAT', push: 'ROLL IN', swing: 'WIND UP', torque: 'RUN THE WRENCH', wave: 'WAVE', lift: 'LIFT', chair: 'HOLD THE MESH'};
const MOVES = {pump: 'PUMP', stab: 'PODGER IN', haul: 'HAUL', lever: 'LINE UP', pinch: 'PINCH', shove: 'SHOVE'};
// (the cone lift: how far up the thumb has come, 0..1 of the band's run, against the game's lift)
function liftK() { return mdown ? (my0 - myNow) / (mcenter()[2] * .9) : 0; }
function liftPg() { return now && typeof now.prog === 'number' && now.prog > 0 ? Math.min(1, now.prog) : 0; }
function meshHeld() { return Object.values(tptr).some(t => t.side < 0); }
// The one short label over the pad, worked out every frame. A hit's word (CLANG!) or the
// finish word borrows its slot for a moment, so words never pile up on the drawing.
// (the ticket names the step; the label only says what the ticket can't: which phase of
// the move you're in, how to fix a mistake, and the finish)
function baseLabel() {
  if (CRANE[mkind]) return craneLabel();
  { const jl = jobLabel(); if (jl !== null) return jl; }
  const np = now && typeof now.prog === 'number' ? now.prog : -1;
  if (mkind === 'swing') return now && now.gold ? 'LET GO!' : (holdOn() ? 'WIND UP' : '');
  if (mkind === 'torque') return now && now.gold ? 'LET GO!' : (holdOn() ? 'RUN THE WRENCH' : '');
  if (mkind === 'clip') return mdir < 0 ? (cflip ? 'SLIDE IT OUT' : 'FLICK UP') : (cthread >= 1 ? (/sling|hook/.test(vb()) ? 'LATCH IT' : 'FLICK DOWN') : '');
  if (mkind === 'wave') return now && now.gold && !/stop/.test(vb()) ? 'STOP!' : '';
  if (mkind === 'shovel') return dug ? 'PLACE IT' : '';
  if (mkind === 'chair') return meshHeld() ? (chairK < 1 ? 'SLIDE IT IN' : '') : '';
  if (mkind === 'lift') return mdown ? 'STEADY' : '';
  if (mkind === 'steady') return np >= .85 ? 'LIFT SLOWLY' : (holdOn() ? 'HOLD STILL' : '');
  return '';
}
let lblShown = '';
// (a ✕ marks what went wrong (TOO EARLY, WRONG WAY). A word that says what to do next has no
// mark and shows pale gold, so "KEEP IT MOVING" can't read as "don't")
function xw(w) { return /^(TOO|WRONG|HALF|MISS|NOT|STILL|OVERLOAD|PAST)/.test(w) ? '✕ ' + w : w; }
function showLabel() {
  const tn = performance.now(), flt = performance.now() - flashAt < (flashLong ? 1000 : 900);
  const fault = tn - faultAt < 200, fl = fault || flt;
  const t = clampTurning() ? '' : (fault ? xw(faultWord) : (flt ? (flashGood ? flashWord : xw(flashWord)) : baseLabel()));
  const k = t + (fl ? ((fault ? false : flashGood) ? '+' : '-') : '');
  if (k === lblShown) return;
  lblShown = k; mlbl.textContent = t;
  // (green: done well; red with a ✕: what went wrong; pale gold, no mark: what to do next)
  mlbl.style.color = fl ? ((!fault && flashGood) ? '#7cd992' : (t.charAt(0) === '✕' ? '#ff8a8d' : '#fff4c2')) : '';
}
// HAUL: two thumbs (or one) pulling down on each half of the pad in turn; each pull is a hand of rope
const hptr = {}; let hlast = 0, rope = 0;
let downAt = -1e9, pumpUp = false, pumpY = 0, strokes = 0, stabbed = false, pumpAt = -1e9, mxNow = 0;
function holdOn() {
  if (mkind === 'chair') return meshHeld();
  if (!mdown || !HOLDS[mkind]) return false;
  if (mkind === 'lift') { const k = liftK(), pg = liftPg(); return k >= pg - .25 && k <= pg + .3; }
  const r = mpad.getBoundingClientRect().height / 2;
  if (mkind === 'pull') return myNow - my0 > r * 0.25 && (/broom|measur|outrigger|boom/i.test((now && now.verb) || '') || performance.now() - mmoved < 350);
  if (mkind === 'push') return my0 - myNow > r * 0.25;
  if (mkind === 'sweep') return performance.now() - mmoved < 300;
  if (mkind === 'wave') return mdir < 0 ? performance.now() - mmovedY < 350 : performance.now() - mmovedX < 300;
  if (mkind === 'swing') return myNow - my0 > r * 0.15;
  if (mkind === 'steady') return Math.abs(myNow - my0) < r * .3 && Math.abs(mxNow - cx0) < r * .3;
  return true;
}
// (while the move's going the game hears it every 0.15 s; letting go stops it at once)
setInterval(() => {
  if (mkind === 'lever' && mdown && lev !== 0) { send('g lever ' + lev.toFixed(2)); levSent = performance.now(); }
  const on = holdOn();
  if (on) send('g on 1'); else if (mon) send('g on 0');
  if (on && !mon) buzz(BUZZ.press);
  mon = on;
}, 150);
function moveAsk() {
  const was = mkind;
  mkind = (now && now.move) || '';
  const np = now && typeof now.prog === 'number' ? now.prog : -1;
  if (was && was !== 'swing' && was !== 'lever' && lastProg >= .85 && (mkind !== was || np < .3) && performance.now() - doneAt > 1500) finish(was);   // (not twice: a flick already finished it)
  else if (was === 'strike' && mkind !== was && /^tap/.test(lastVb) && lastHit > stepAt) finish('strike');   // (tapping found it)
  // (the sledge's ring is its swing power, not the job: the pin's home when the step moves on after good blows)
  if (was === 'swing' && mkind !== 'swing' && pinIn >= .6) finish('swing');
  lastProg = mkind ? np : -1;
  if (mkind === 'clip' && was !== 'clip') { cthread = 0; csnap = false; cflip = false; slingLegs = 0; }
  if (mkind === 'shovel' && was !== 'shovel') dug = false;
  if (mkind === 'push' && was !== 'push') { pushHold = 0; pushShow = 0; }
  if (mkind !== was && /^(lift|pinch|chair|shove)$/.test(mkind)) { pushHold = 0; pushShow = 0; pinchK = 0; pinchD0 = 0; chairK = 0; shoved = false; rollShow = 0; }
  if (mkind) lastVb = vb();
  if (mkind === 'pump' && was !== 'pump') strokes = 0;
  if (mkind === 'haul' && was !== 'haul') hlast = 0;
  mdir = (now && now.dir) || 1;
  document.body.classList.toggle('mvask', !!mkind);
  // (a finish burst plays out on the pad before it gives way to a plain button)
  const linger = !mkind && performance.now() - doneAt < 1000;
  document.body.classList.toggle('mv', (!!mkind || linger) && !simpleA);
  if (linger) setTimeout(() => { if (!mkind) document.body.classList.remove('mv'); }, 1020 - (performance.now() - doneAt));
  mswap.textContent = simpleA ? 'HOLD ⇄ MOVES' : 'HOLD ⇄ A';
  if (mkind === 'lever' && was !== 'lever') { lev = 0; levSent = 0; }
  if (mkind !== was) { idleSince = stepAt = performance.now(); misses = 0; idleSnd = 0; mswap.classList.remove('offer'); }
  const two = !simpleA && /^(haul|pinch|chair)$/.test(mkind);
  document.body.classList.toggle('haul2', two);
  zone.querySelector('.lbl').textContent = two ? {haul: 'LEFT HAND: PULL DOWN', pinch: 'LEFT THUMB: PUSH IN →', chair: 'LEFT THUMB: HOLD THE MESH'}[mkind] : 'Stick';
  if (mkind === 'swing' && was !== 'swing') pinIn = 0;
  craneAsk(was);
  if (mkind) showLabel();
}
// (held for half a second, so a swipe that slides off the pad onto it can't switch by accident)
let swapHold = null;
mswap.addEventListener('pointerdown', (e) => {
  e.preventDefault(); mswap.classList.add('holding');
  swapHold = setTimeout(() => {
    swapHold = null; mswap.classList.remove('holding'); simpleA = !simpleA; if (simpleA && mkind) send('ml simple');
    try { localStorage.setItem('pd_simple', simpleA ? '1' : '0'); } catch (err) {}
    buzz(BUZZ.press); moveAsk();
  }, 500);
});
['pointerup', 'pointercancel', 'pointerleave'].forEach(t => mswap.addEventListener(t, () => { if (swapHold) { clearTimeout(swapHold); swapHold = null; } mswap.classList.remove('holding'); }));
function mcenter() { const r = mpad.getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height / 2, r.width / 2]; }
// A knock on the line comes back from the game as what it sounded like: a ring (clear, move
// along), dull (packed with concrete) or the thud right on the plug. The pad shows it: ringing
// arcs, or a short flat thud with the pipe drawn full
let heardId = '', heardWord = '', heardAt = -1e9;
function heardNow() {
  const h = now && now.heard; if (!h || h === heardId) return;
  const first = heardId === ''; heardId = h; if (first && performance.now() - lastHit > 1500) return;   // (an old one, from before this pad)
  heardWord = h.split(':')[0]; heardAt = performance.now();
  if (heardWord === 'ring') { flash('RINGS: MOVE ALONG', false); snd('clink'); }
  else if (heardWord === 'dull') { flash('DULL: GO ON UP', false); snd('creak'); buzz(BUZZ.press); }
  else { flash('THUD: THE PLUG', true); snd('clack'); buzz(BUZZ.gold); shake(8); }
}
function strike() {
  if (clampTurning()) return;
  const t = performance.now(), clean = t - lastHit >= RING_MS;
  lastHit = t;
  send('g strike ' + (clean ? 1 : 0));
  buzz(clean ? BUZZ.gold : BUZZ.press); snd(clean ? 'clink' : 'tick');
  if (clean && /^(tap|knock)/.test(vb())) flash('LISTEN…', false); else flash(clean ? 'CLANG!' : 'TOO EARLY', clean); shake(clean ? 7 : 3);
  if (clean) beat();
  if (!clean) {
    for (let i = parts.length - 1; i >= 0; i--) if (!parts[i].round) parts.splice(i, 1);
    const [cx, cy, r] = mcenter();
    for (let i = 0; i < 4; i++) { const a = -Math.PI / 2 + (Math.random() - .5) * 2; parts.push({x: cx, y: cy + r * .1, vx: Math.cos(a) * 50, vy: Math.sin(a) * 50, life: 0, max: .4, size: 9, rot: 0, c: '#8a8f98', round: true}); }
  } else {
    const [cx, cy, r] = mcenter();
    for (let i = 0; i < 14; i++) { const a = Math.random() * Math.PI * 2; parts.push({x: cx + Math.cos(a) * r * .3, y: cy + Math.sin(a) * r * .3, vx: Math.cos(a) * 160, vy: Math.sin(a) * 160 - 60, life: 0, max: .5, size: 6, rot: 0}); }
  }
}
// The R-clip: the leg slides through the pin as the thumb goes right (half the
// pad's width is all the way); once it's through, a flick down snaps it over.
function clipMove(e) {
  const [, , r] = mcenter();
  if (mdir < 0) {
    // taking it off: flick the loop up off the pin, then slide the leg out to the left
    if (!cflip) {
      if (my0 - e.clientY > r * .35) { cflip = true; my0 = e.clientY; cx0 = e.clientX; snd('tick'); buzz(BUZZ.press); beat(); }
      else if (e.clientY - my0 > r * .35 || cx0 - e.clientX > r * .35) nope('FLICK UP FIRST');
      return;
    }
    const k = Math.max(0, Math.min(1, (cx0 - e.clientX) / r));
    if (k > cthread && !csnap) {
      cthread = k;
      const t = performance.now();
      if (cthread >= 1 || t - csent > 60) { send('g clip ' + cthread.toFixed(2)); csent = t; }
      if (cthread >= 1) { csnap = true; snapAt = t; snd('clink'); finish('clip'); }
    }
    return;
  }
  if (cthread < 1) {
    if (e.clientY - my0 > r * .35 && e.clientX - cx0 < r * .3) nope('SLIDE IN FIRST');
    const k = Math.max(0, Math.min(1, (e.clientX - cx0) / r));
    if (k > cthread) {
      cthread = k;
      const t = performance.now();
      if (cthread >= 1 || t - csent > 60) { send('g clip ' + cthread.toFixed(2)); csent = t; }
      if (cthread >= 1) { buzz(BUZZ.press); snd('tick'); my0 = e.clientY; }
    }
  }
  if (cthread >= 1 && !csnap && e.clientY - my0 > r * .35) {
    csnap = true; snapAt = performance.now();
    send('g clip 2');
    // (a sling has four legs: each one hooked on is a beat, the last one's the finish)
    if (/sling/.test(vb())) { slingLegs = Math.min(4, slingLegs + 1); flash('LEG ' + slingLegs + ' OF 4', true); beat(); snd('clink'); buzz(BUZZ.gold); shake(4); }
    else finish('clip');
    const [cx, cy] = mcenter();
    for (let i = 0; i < 12; i++) { const a = Math.random() * Math.PI * 2; parts.push({x: cx, y: cy, vx: Math.cos(a) * 140, vy: Math.sin(a) * 140 - 50, life: 0, max: .45, size: 5, rot: 0}); }
  }
}
function sendTwist(force) {
  const t = performance.now();
  if (twistAcc !== 0 && (force || t - twistSent > 50)) { send('g twist ' + twistAcc.toFixed(3)); twistAcc = 0; twistSent = t; }
}
mpad.addEventListener('pointerdown', (e) => {
  e.preventDefault();
  try { mpad.setPointerCapture(e.pointerId); } catch (err) {}
  mptr = e.pointerId;
  const [cx, cy] = mcenter();
  mang = Math.atan2(e.clientY - cy, e.clientX - cx);
  mdown = true; my0 = myNow = pumpY = e.clientY; cx0 = mxNow = e.clientX; stabbed = false; downAt = idleSince = performance.now(); idleT = 0;
  { const pr = mpad.getBoundingClientRect(); trail = [[e.clientX - pr.left, e.clientY - pr.top]]; }
  if (mkind === 'strike') strike();
});
mpad.addEventListener('pointermove', (e) => {
  if (e.pointerId !== mptr) return;
  if (Math.abs(e.clientY - myNow) > 2 || Math.abs(e.clientX - mxNow) > 2) mmoved = performance.now();
  if (Math.abs(e.clientX - mxNow) > 2) mmovedX = performance.now();
  if (Math.abs(e.clientY - myNow) > 2) mmovedY = performance.now();
  { const pr = mpad.getBoundingClientRect(); trail.push([e.clientX - pr.left, e.clientY - pr.top]); if (trail.length > 30) trail.shift(); }
  myNow = e.clientY; mxNow = e.clientX;
  if (mkind === 'clip') { clipMove(e); return; }
  if (mkind === 'shovel') {
    // dig in (down), then throw it up and over (up): one shovelful
    const r = mcenter()[2];
    if (!dug && e.clientY - my0 > r * .3) { dug = true; digY = e.clientY; snd('tick'); }
    else if (dug) {
      digY = Math.max(digY, e.clientY);
      if (digY - e.clientY > r * .35) {
        dug = false; my0 = e.clientY; send('g shovel 1'); beat(); shake(3); snd('whoosh'); buzz(BUZZ.press); tossAt = performance.now();
        if (/scoop/.test(vb())) setTimeout(() => finish('shovel'), 450);   // (one scoop and it's back in the barrow)
      }
    } else if (my0 - e.clientY > r * .35) { if (performance.now() - tossAt > 600) nope('DIG IN FIRST'); my0 = e.clientY; }   // (not the follow-through of a toss)
    myNow = e.clientY; mxNow = e.clientX;
    return;
  }
  { const r = mcenter()[2], dy = e.clientY - my0;
    if (mkind === 'wave' && mdir > 0 && Math.abs(dy) > r * .45 && Math.abs(e.clientX - cx0) < r * .15) nope('SIDE TO SIDE');
    if (mkind === 'wave' && mdir < 0 && Math.abs(e.clientX - cx0) > r * .45 && Math.abs(dy) < r * .15) nope('TOWARD YOU');
    if ((mkind === 'push' || mkind === 'lift' || (mkind === 'shove' && shoveAt < downAt)) && dy > r * .3) nope('WRONG WAY');
    else if (mkind === 'pull' && dy < -r * .3) nope('WRONG WAY');
    else if (mkind === 'steady' && !(now && now.prog >= .85) && performance.now() - downAt > 400 && !holdOn() && Math.hypot(e.clientY - my0, e.clientX - cx0) > r * .3) nope('KEEP IT STILL');
    else if (mkind === 'lever' && levDraw < -.4) nope('WRONG WAY'); }
  if (mkind === 'lever') {
    // (rock the podger's handle: thumb up or down from where it landed; the game reads it like a stick)
    const r = mcenter()[2];
    // (the arrow says which way the handle goes; along it is the right way, whatever
    // that means for the game's stick: mdir's sign)
    const dn = mdir < 0 ? 1 : -1, along = (e.clientY - my0) / (r * .4) * dn;
    levDraw = Math.max(-1, Math.min(1, along)); lev = levDraw * mdir;
    const t = performance.now();
    if (t - levSent > 90) { send('g lever ' + lev.toFixed(2)); levSent = t; }
    return;
  }
  if (mkind === 'shove') {
    // a shove: a short flick up; come back down a little and it's ready for the next one
    const r = mcenter()[2];
    if (!shoved && my0 - e.clientY > r * .25) { shoved = true; shoveMin = e.clientY; send('g shove 1'); shoveAt = performance.now(); beat(); shake(4); snd('clack'); buzz(BUZZ.press); }
    else if (shoved) { shoveMin = Math.min(shoveMin, e.clientY); if (e.clientY - shoveMin > r * .1) { shoved = false; my0 = e.clientY; } }
    return;
  }
  if (mkind === 'pump' || mkind === 'stab') { const r = mcenter()[2];
    if (mkind === 'stab' && !stabbed && /hose/.test(vb()) && now && now.prog >= 0 && now.prog < .97 && my0 - e.clientY > r * .3) nope('TOO EARLY');   // (the slurry's not there yet)
    else if (mkind === 'stab' && !stabbed && (my0 - e.clientY > r * .3 || (!/hose/.test(vb()) && cx0 - e.clientX > r * .3))) { stabbed = true; send('g stab 1'); snd('clack'); finish('stab'); }
    if (mkind === 'pump') {
      // (a stroke is the handle up then back down, each leg a third of the pad or more)
      if (!pumpUp && pumpY - e.clientY > r * .3) { pumpUp = true; pumpY = e.clientY; }
      else if (pumpUp && e.clientY - pumpY > r * .3) { pumpUp = false; pumpY = e.clientY; strokes++; pumpAt = performance.now(); shake(3); beat(); send('g pump 1'); buzz(BUZZ.press); snd('creak'); }
      else if (pumpUp ? e.clientY < pumpY : e.clientY > pumpY) pumpY = e.clientY;
    }
    return; }
  if (mkind !== 'twist') return;
  const [cx, cy, r] = mcenter();
  if (Math.hypot(e.clientX - cx, e.clientY - cy) < r * .2) return;
  const a = Math.atan2(e.clientY - cy, e.clientX - cx);
  let d = a - mang; mang = a;
  if (d > Math.PI) d -= Math.PI * 2; else if (d < -Math.PI) d += Math.PI * 2;
  twistAcc += d;
  if (d * mdir > 0) { nutAng += d; wrongTurn = 0; tick += Math.abs(d); if (tick > Math.PI / 2) { tick = 0; buzz(BUZZ.press); snd('tick'); beat(); } }
  else if ((wrongTurn += Math.abs(d)) > Math.PI / 2) { wrongTurn = 0; nope('WRONG WAY'); }
  sendTwist(false);
});
const mup = (e) => {
  if (e.pointerId !== mptr) return;
  // (the swing: the game's gold says if that was a good one; a pump leg cut short doesn't count)
  if (mkind === 'swing' && now && now.prog > 0) swingWord = now.gold ? 'CLANG!' : (now.prog < .6 ? 'TOO EARLY' : 'TOO LATE');
  if (mkind === 'pump' && Math.abs(e.clientY - my0) > mcenter()[2] * .12 && Math.abs(e.clientY - pumpY) < mcenter()[2] * .3 && performance.now() - pumpAt > 400) flash('FULL STROKES', false);
  if (mkind === 'lever' && lev !== 0) { lev = 0; levDraw = 0; send('g lever 0'); }
  {
    const r = mcenter()[2], dy = e.clientY - my0, quick = performance.now() - downAt < 250;
    const np = now && typeof now.prog === 'number' ? now.prog : -1;
    if (mkind === 'swing' && !(now && now.prog > 0)) nope('DRAG DOWN');
    else if (mkind === 'steady' && np >= 0 && np < .85 && performance.now() - downAt > 300) nope('STILL BUBBLING');
    else if (mkind === 'shove' && quick && Math.abs(dy) < r * .1) nope('FLICK UP');
    else if ((mkind === 'pull' || mkind === 'push' || mkind === 'lift' || mkind === 'sweep' || mkind === 'steady' || mkind === 'pump' || mkind === 'lever') && quick && Math.abs(dy) < r * .1) nope(mkind === 'steady' ? 'PRESS AND HOLD' : (mkind === 'pump' ? 'UP AND DOWN' : mkind === 'lever' ? 'ROCK IT' : 'DRAG IT'));
    else if ((mkind === 'shovel' || mkind === 'wave') && quick && Math.abs(dy) < r * .1 && Math.abs(e.clientX - cx0) < r * .1) nope(mkind === 'shovel' ? 'DRAG DOWN' : 'SWIPE IT');
    else if (mkind === 'stab' && !stabbed && /hose/.test(vb()) && dy > r * .3) nope('WRONG WAY');
    else if (mkind === 'stab' && !stabbed && !/hose/.test(vb()) && (dy > r * .3 || e.clientX - cx0 > r * .3)) nope('ALONG THE BAR');
  }
  if (mkind === 'swing' && now && now.prog > 0) { swingAt = performance.now(); swingFrom = now.prog; swingGood = !!now.gold; }
  if (mkind === 'shove') shoved = false;
  mptr = null; mdown = false; sendTwist(true);
  if (mon) { send('g on 0'); mon = false; }
};
mpad.addEventListener('pointerup', mup);
mpad.addEventListener('pointerdown', (e) => {
  if (mkind !== 'haul') return;
  try { mpad.setPointerCapture(e.pointerId); } catch (err) {}
  const [cx] = mcenter();
  hptr[e.pointerId] = {y: e.clientY, side: e.clientX < cx ? -1 : 1, done: false};
});
mpad.addEventListener('pointermove', (e) => haulMove(e));
function haulMove(e) {
  const h = hptr[e.pointerId];
  if (mkind !== 'haul' || !h) return;
  h.cur = e.clientY;
  const r = mcenter()[2];
  if (!h.done && e.clientY - h.y > r * .25) {
    h.done = true;
    send('g haul ' + h.side);
    if (h.side !== hlast || performance.now() - lastHandAt > 1500) { hlast = h.side; rope++; lastHandAt = performance.now(); beat(); buzz(BUZZ.press); snd('whoosh'); }
    else nope('OTHER HAND');
  } else if (h.done && h.y - e.clientY > 0 && e.clientY < h.y + r * .05) { h.done = false; }
  if (e.clientY < h.y) h.y = e.clientY;
}
['pointerup', 'pointercancel'].forEach(t => mpad.addEventListener(t, (e) => { delete hptr[e.pointerId]; }));
// PINCH and CHAIR: every thumb on the pad, which half it landed on, and where it is
mpad.addEventListener('pointerdown', (e) => {
  if (mkind !== 'pinch' && mkind !== 'chair') return;
  try { mpad.setPointerCapture(e.pointerId); } catch (err) {}
  const [cx] = mcenter();
  tptr[e.pointerId] = {x: e.clientX, y: e.clientY, px: e.clientX, x0: e.clientX, side: e.clientX < cx ? -1 : 1, t: performance.now()};
  if (mkind === 'pinch' && Object.keys(tptr).length === 2 && !squeezing()) {
    const [a, b] = Object.values(tptr); pinchD0 = Math.max(Math.hypot(a.x - b.x, a.y - b.y), mcenter()[2] * .4); pinchTick = 0;
  }
  if (mkind === 'chair' && e.clientX < cx) { snd('tick'); buzz(BUZZ.press); }
});
// (the second hand can also be the left thumb in the stick box, as the haul does: it holds the
// mesh up for a chair, or pushes its half of the clamp in toward the right thumb's for a pinch)
function squeezing() { return Object.values(tptr).some(t => t.zone); }
mpad.addEventListener('pointermove', twoMove);
function twoMove(e) {
  const tp = tptr[e.pointerId];
  if (!tp || (mkind !== 'pinch' && mkind !== 'chair')) return;
  const r = mcenter()[2], px = tp.x;
  tp.x = e.clientX; tp.y = e.clientY;
  const all = Object.values(tptr), tn = performance.now();
  if (mkind === 'pinch') {
    if (all.length < 2) { if (!tp.zone && Math.abs(tp.x - tp.px) > r * .35 && tn - tp.t > 300) nope('TWO THUMBS'); return; }
    let k;
    if (squeezing()) {
      // left thumb pushes right, right thumb pushes left: each brings its half in
      const L = all.find(t => t.zone), R = all.find(t => !t.zone);
      if (!R) return;
      if (tp.zone ? tp.x0 - tp.x > r * .3 : tp.x - tp.x0 > r * .3) nope('PUSH THEM IN');
      const lin = Math.max(0, Math.min(r * .45, L.x - L.x0)), rin = Math.max(0, Math.min(r * .45, R.x0 - R.x));
      k = (lin + rin) / (r * .9);
    } else {
      const [a, b] = all, d = Math.hypot(a.x - b.x, a.y - b.y), goal = Math.min(pinchD0 * .5, r * .6);
      k = Math.max(0, Math.min(1, (pinchD0 - d) / Math.max(1, pinchD0 - goal)));
    }
    if (k >= 1 && pinchK < 1) { snd('clink'); shake(5); }
    else if (Math.floor(k * 4) > pinchTick) { beat(); snd('tick'); buzz(BUZZ.press); }
    pinchTick = Math.floor(k * 4); pinchK = k;
    if (k >= 1 || tn - pinchSent > 60) { send('g pinch ' + k.toFixed(2)); pinchSent = tn; }
    return;
  }
  // chair: the right thumb slides it in (to the left), only while the left one holds the mesh up
  if (tp.side > 0) {
    const dx = (px - tp.x) / (r * .55);
    if (dx > 0 && !meshHeld()) { if (tp.px - tp.x > r * .2) nope('NOT HELD UP'); return; }
    if (dx > 0 && chairK < 1) {
      const was = chairK; chairK = Math.min(1, chairK + dx);
      if (Math.floor(chairK * 3) > Math.floor(was * 3)) { beat(); snd('tick'); }
      if (chairK >= 1 || tn - chairSent > 60) { send('g chair ' + chairK.toFixed(2)); chairSent = tn; }
    } else if (dx < 0 && tp.x - tp.px > r * .3) nope('WRONG WAY');
  }
}
['pointerup', 'pointercancel'].forEach(t => mpad.addEventListener(t, twoUp));
function twoUp(e) {
  if (!tptr[e.pointerId]) return;
  delete tptr[e.pointerId];
  // (the clamp springs open if the thumbs come off before it's shut)
  if (mkind === 'pinch' && pinchK < 1) { if (pinchK > .15) nope('HOLD TILL SHUT'); pinchK = 0; pinchD0 = 0; pinchTick = 0; send('g pinch 0'); }
  if (mkind === 'pinch' && Object.keys(tptr).length === 1) pinchD0 = 0;
}
mpad.addEventListener('pointercancel', mup);
// a big motion arrow on the pad (both ends for a there-and-back move) and a see-through thumb doing it
function marrow(x1, y1, x2, y2, both) {
  const a = Math.atan2(y2 - y1, x2 - x1), hl = Math.hypot(x2 - x1, y2 - y1) * .22;
  // (after a mistake the right-way arrow stays gold and grows a touch, so it reads as "this way")
  const grow = performance.now() - nopeAt < 600 ? 1 + .25 * Math.sin((performance.now() - nopeAt) / 600 * Math.PI) : 1;
  if (grow > 1) { const mx = (x1 + x2) / 2, my = (y1 + y2) / 2; x1 = mx + (x1 - mx) * grow; x2 = mx + (x2 - mx) * grow; y1 = my + (y1 - my) * grow; y2 = my + (y2 - my) * grow; }
  mg.strokeStyle = 'rgba(255,210,63,.9)'; mg.fillStyle = mg.strokeStyle; mg.lineWidth = hl * .35; mg.lineCap = 'round';
  mg.beginPath(); mg.moveTo(x1, y1); mg.lineTo(x2, y2); mg.stroke();
  const head = (x, y, a) => { mg.beginPath(); mg.moveTo(x + Math.cos(a) * hl * .4, y + Math.sin(a) * hl * .4); mg.lineTo(x + Math.cos(a + 2.5) * hl, y + Math.sin(a + 2.5) * hl); mg.lineTo(x + Math.cos(a - 2.5) * hl, y + Math.sin(a - 2.5) * hl); mg.closePath(); mg.fill(); };
  head(x2, y2, a); if (both) head(x1, y1, a + Math.PI);
}
// ---- the finish burst and the phone's own sounds (Web Audio: iPhones too, once a thumb's touched the page)
let doneAt = -1e9, actx = null, lastProg = -1;
function snd(kind) {
  try {
    if (!actx) actx = new (window.AudioContext || window.webkitAudioContext)();
    if (actx.state === 'suspended') actx.resume();
    const t = actx.currentTime, o = actx.createOscillator(), g = actx.createGain();
    const v = {clink: [1800, 900, .07, 'square', .12], clack: [420, 160, .09, 'square', .18], tick: [1200, 1200, .03, 'square', .07],
      whoosh: [300, 120, .18, 'sawtooth', .07], done: [660, 990, .22, 'triangle', .2], creak: [180, 260, .12, 'sawtooth', .06],
      nope: [150, 90, .16, 'square', .12], nudge: [520, 520, .06, 'sine', .08],
      splat: [220, 90, .1, 'sine', .14], beep: [1040, 1040, .14, 'square', .05]}[kind] || [800, 800, .05, 'sine', .1];
    o.type = v[3]; o.frequency.setValueAtTime(v[0], t); o.frequency.exponentialRampToValueAtTime(v[1], t + v[2]);
    g.gain.setValueAtTime(v[4], t); g.gain.exponentialRampToValueAtTime(.001, t + v[2] + .05);
    o.connect(g); g.connect(actx.destination); o.start(t); o.stop(t + v[2] + .06);
  } catch (e) {}
}
// (each move finishes with its own word, and steel throws sparks while concrete throws wet grey splashes)
const DONE_WORD = {clip: 'CLIPPED!', pump: 'JACKED UP!', push: 'ROLLED IN!', stab: 'PODGER IN!', swing: 'PIN HOME!', haul: 'HAULED IN!',
  strike: 'DRIVEN HOME!', steady: 'COMPACTED!', pull: 'SCREEDED!', sweep: 'FLOATED!', shovel: 'SPREAD!', wave: 'DONE!',
  lift: 'LIFTED!', pinch: 'CLOSED!', chair: 'CHAIR IN!', shove: 'ROLLED IN!'};
const WET = {steady: 1, pull: 1, sweep: 1, shovel: 1, lift: 1, chair: 1};
let doneWord = '', flashAt = -1e9, flashWord = '', flashGood = true, flashLong = false, shakeAt = -1e9, shakeAmp = 0, shook = false;
let jackShow = 0, bigGhost = false, rollShow = 0, haulShow = 0, lev = 0, levDraw = 0, levSent = 0, pinIn = 0, swingAt = -1e9, swingFrom = 0, swingGood = false, swingHit = false, swingWord = '';
function finish(kind) {
  kind = kind || mkind;
  doneAt = performance.now(); snd('done'); buzz(BUZZ.done);
  const fv = lastVb;
  const VWORD = kind === 'pump' && /rod/.test(fv) ? 'RODDED!' : (kind === 'push' ? (/lift/.test(fv) ? 'LIFTED!' : /seal/.test(fv) ? 'SEATED!' : /chair/.test(fv) ? 'CHAIR IN!' : /feet/.test(fv) ? (/ in$/.test(fv) ? 'FEET IN!' : 'FEET OUT!') : /fit|stand/.test(fv) ? 'FITTED!' : '') : kind === 'clip' ? (mdir < 0 ? (/hook|sling/.test(fv) ? 'HOOK OFF!' : 'CLIP OFF!') : /send it up/.test(fv) ? 'HOOKED ON!' : /sling|hook/.test(fv) ? 'SLUNG!' : '') : kind === 'wave' ? (/hose/.test(fv) ? 'HOSED DOWN!' : 'SPOTTED!') : '');
  // (the pump and hose jobs: their own finish words, not the climb's)
  const JOBW = kind === 'shovel' && /tyre/.test(fv) ? 'DUG OUT!' : kind === 'push' && /tyre/.test(fv) ? 'WEDGED IN!' : kind === 'haul' && /board/.test(fv) ? 'GOT IT!' : kind === 'strike' && /^tap/.test(fv) ? 'FOUND IT!' : kind === 'push' && /bucket/.test(fv) ? 'BUCKETS IN!' : kind === 'push' && /waste/.test(fv) ? 'BAGGED!' : kind === 'push' && /tip|bag/.test(fv) ? 'SLURRY IN!' : kind === 'push' && /end hose/.test(fv) ? 'SPONGE IN!' : kind === 'push' && /sponge|ball/.test(fv) ? 'BALL IN!' : kind === 'twist' && /blow|tank/.test(fv) ? 'BLOWN BACK!' : kind === 'twist' && /tap|valve|water/.test(fv) ? 'WATER ON!' : kind === 'haul' && /coil/.test(fv) ? 'COILED!' : kind === 'pinch' && /hose/.test(fv) ? 'PINCHED!' : kind === 'stab' && /hose/.test(fv) ? 'HOSE UP!' : kind === 'wave' && /spray/.test(fv) ? 'OILED UP!' : kind === 'wave' && /truck in/.test(fv) ? 'WAVED IN!' : kind === 'pull' && /outrigger/.test(fv) ? 'LEG SET!' : /boom/.test(fv) && (kind === 'push' || kind === 'pull') ? (kind === 'push' ? 'BOOM UP!' : 'FOLDED!') : kind === 'shovel' && /scoop/.test(fv) ? 'SCOOPED!' : kind === 'pull' && /measur/.test(fv) ? (lastMM >= 0 ? (Math.round(lastMM / 5) * 5) + ' MM!' : 'MEASURED!') : '';
  doneWord = JOBW ? JOBW : VWORD ? VWORD : kind === 'twist' ? (mdir > 0 ? 'TIGHT!' : 'UNDONE!') : (kind === 'pull' && /broom/i.test((now && now.verb) || '') ? 'BROOMED!' : (DONE_WORD[kind] || 'DONE!'));
  flash(doneWord, true); flashLong = true; shake(6);
  // (water ends in spray, a truck in a puff of exhaust)
  const [cx, cy, r] = mcenter(), tone = kind === 'wave' ? (/hose/.test(fv) ? '#a0d2ff' : '#8a8f98') : (WET[kind] || (kind === 'push' && /lift|chair/.test(fv)) || (kind === 'pump' && /rod/.test(fv)) ? '#9a9da6' : '');
  for (let i = 0; i < 18; i++) { const a = Math.random() * Math.PI * 2, sp = 120 + Math.random() * 140; parts.push({x: cx, y: cy, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp - 80, life: 0, max: .6, size: tone ? 8 : 7, rot: 0, c: tone || (i % 3 ? '#ffd23f' : '#fff4c2'), round: !!tone}); }
}
// a short word on the pad for one hit: good (CLANG!) or how to fix it (TOO SOON, FULL STROKES)
function flash(t, good) { flashAt = performance.now(); flashWord = t; flashGood = good; flashLong = false; showLabel(); }
// (a hit lands: the pad jolts for a tenth of a second)
function shake(px) { shakeAt = performance.now(); shakeAmp = px; }
// Not like that: the label says how to fix it (red), a dull thud, a short buzz, the arrow
// blinks red and the pad gives a small shake. Never more than one every 0.7 s.
let nopeAt = -1e9, idleT = 0, idleSince = performance.now(), wrongTurn = 0, lastHandAt = -1e9;
let faultAt = -1e9, faultWord = '', faultOn = false, misses = 0, stepAt = performance.now(), idleSnd = 0, trail = [];
function quietNow() { const n = performance.now(); return n - doneAt < 700 || n - stepAt < 400; }
function nope(t) {
  const n = performance.now();
  if (n - nopeAt < 700 || quietNow()) return;
  (window.__flt = window.__flt || []).push(t);
  nopeAt = n; misses++; flash(t, false); snd('nope'); buzz(BUZZ.press); shake(3); send('ml fix ' + t);
  redTrail = trail.slice(-14); redAt = n;
}
// a fault that lasts (thumb parked, float held still): thud once, then the word stays up while it lasts
function fault(t) {
  if (quietNow()) return;
  const n = performance.now();
  if (!faultOn || faultWord !== t) { (window.__flt = window.__flt || []).push(t); faultOn = true; misses++; snd('nope'); buzz(BUZZ.press); redTrail = trail.slice(-14); redAt = n; send('ml fix ' + t); }
  faultWord = t; faultAt = n;
}
let redTrail = [], redAt = -1e9, beatAt = -1e9;
function beat() { beatAt = performance.now(); }
// a row of n pips, `done` of them filled with a tick: legs hooked, layers rodded (a shape, not just a colour)
function pips(n, done, x, y, r) {
  for (let i = 0; i < n; i++) {
    const px = x + (i - (n - 1) / 2) * r * .2, pr = r * .065;
    mg.lineWidth = r * .02; mg.strokeStyle = '#f4f2ec'; mg.fillStyle = i < done ? '#7cd992' : 'rgba(0,0,0,0)';
    mg.beginPath(); mg.arc(px, y, pr, 0, Math.PI * 2); mg.fill(); mg.stroke();
    if (i < done) { mg.strokeStyle = '#15171d'; mg.lineWidth = r * .025; mg.beginPath(); mg.moveTo(px - pr * .5, y); mg.lineTo(px - pr * .1, y + pr * .4); mg.lineTo(px + pr * .55, y - pr * .4); mg.stroke(); }
  }
}
function hookPips() { return mdir > 0 && /sling/.test(vb()); }
function word(t, hot, x, y) {
  const r = mcv.clientWidth / 2;
  mg.font = '800 ' + Math.round(r * .2) + 'px "Barlow Condensed","Arial Narrow",sans-serif'; mg.textAlign = 'center'; mg.textBaseline = 'middle';
  mg.lineWidth = r * .05; mg.strokeStyle = '#15171d'; mg.strokeText(t, x, y);
  mg.fillStyle = hot ? '#ffd23f' : '#f4f2ec'; mg.fillText(t, x, y);
}
function ghost(path, back, per) {
  const t = (performance.now() / (per || (bigGhost ? 1700 : 1100))) % 1, k = back ? (1 - Math.cos(t * Math.PI * 2)) / 2 : Math.min(1, t * 1.3);
  const x = path[0] + (path[2] - path[0]) * k, y = path[1] + (path[3] - path[1]) * k, r = mcv.clientWidth * (bigGhost ? .09 : .065);
  const fade = back ? .75 : .75 * (1 - Math.max(0, t - .75) * 4);
  // (a trail of where it's been, so it reads as a hint, not a real touch)
  for (let i = 3; i >= 1; i--) {
    const kk = back ? (1 - Math.cos((t - i * .04) * Math.PI * 2)) / 2 : Math.max(0, Math.min(1, (t - i * .05) * 1.3));
    mg.globalAlpha = fade * (.3 - i * .07); mg.fillStyle = '#fff';
    mg.beginPath(); mg.arc(path[0] + (path[2] - path[0]) * kk, path[1] + (path[3] - path[1]) * kk, r * .45, 0, Math.PI * 2); mg.fill();
  }
  mg.globalAlpha = fade;
  mg.globalAlpha = Math.min(1, fade * 1.25);
  mg.fillStyle = 'rgba(255,255,255,.42)'; mg.strokeStyle = '#fff'; mg.lineWidth = r * .16; mg.setLineDash([r * .3, r * .22]);
  mg.beginPath(); mg.ellipse(x, y, r * .8, r, 0, 0, Math.PI * 2); mg.fill(); mg.stroke(); mg.setLineDash([]);
  mg.globalAlpha = 1;
}
// The wedge clamp looking down the pipe: the pipe end-on (its wall, the concrete in it, the
// rubber gasket round the joint) and the clamp's two half-rings hinged at the bottom, swung
// apart by `a` radians. `inks` colours each half's rim, `proud` has a half sitting high and a
// touch crooked on the gasket, still shut (not hammered down yet), and the wedge rides captive in the left lug, its tip at `wy` (lug frame)
function clampEnd(cx, cY, r, a, inks, proud, wy) {
  const Rc = r * .42, hy = cY + Rc, lw = r * .13, lh = r * .14;
  mg.fillStyle = '#7d8088'; mg.beginPath(); mg.arc(cx, cY, r * .35, 0, Math.PI * 2); mg.fill();
  mg.fillStyle = '#9a9da6'; mg.beginPath(); mg.arc(cx, cY, r * .27, 0, Math.PI * 2); mg.fill();
  mg.strokeStyle = '#15171d'; mg.lineWidth = r * .025; mg.beginPath(); mg.arc(cx, cY, r * .365, 0, Math.PI * 2); mg.stroke();
  for (const sd of [-1, 1]) {
    const i = sd < 0 ? 0 : 1, ink = inks[i];
    mg.save(); mg.translate(cx, hy - proud[i] * r * .05); mg.rotate(sd * a - sd * proud[i] * .05);
    // the half-ring: from the hinge round its side to the top
    mg.strokeStyle = '#5d606b'; mg.lineWidth = r * .1; mg.lineCap = 'butt';
    mg.beginPath(); mg.arc(0, -Rc, Rc, Math.PI / 2, sd < 0 ? Math.PI * 1.5 - .05 : -Math.PI / 2 + .05, sd > 0); mg.stroke();
    mg.strokeStyle = ink; mg.lineWidth = r * (ink === '#ffd23f' ? .035 : .022);
    mg.beginPath(); mg.arc(0, -Rc, Rc + r * .05, Math.PI / 2, sd < 0 ? Math.PI * 1.5 - .05 : -Math.PI / 2 + .05, sd > 0); mg.stroke();
    // its lug at the top
    mg.fillStyle = '#9a978f'; mg.lineWidth = r * .022;
    mg.beginPath(); mg.rect(sd < 0 ? -lw - r * .005 : r * .005, -2 * Rc - lh + r * .03, lw, lh); mg.fill(); mg.stroke();
    if (sd < 0) {
      // the wedge runs along the pipe, through both lugs (John's photo, 5 Dec), so looking down
      // the pipe you see its head end-on: a square block across the lugs' join
      const hw = r * .1, ly = -2 * Rc - lh / 2 + r * .03;
      mg.fillStyle = '#e4e0d4'; mg.strokeStyle = '#15171d'; mg.lineWidth = r * .015;
      mg.beginPath(); mg.rect(-hw, ly - hw * .7, hw * 2, hw * 1.4); mg.fill(); mg.stroke();
      mg.fillStyle = '#c4c0b6'; mg.beginPath(); mg.rect(-hw * .45, ly - hw * .3, hw * .9, hw * .6); mg.fill();
    }
    mg.restore();
  }
  mg.fillStyle = '#c4c0b6'; mg.beginPath(); mg.arc(cx, hy - (proud[0] + proud[1]) / 2 * r * .05, r * .04, 0, Math.PI * 2); mg.fill();       // (the hinge)
}
// The same clamp side on, for driving the wedge: the pipe joint across the pad, the clamp's
// band square across it, its lugs on top, and the wedge lying ALONG the pipe through them (as
// on John's photo, 5 Dec): head on the left, its taper running right through the lugs. `k` is how
// far it's driven (0 knocked back, 1 home); driving it pulls the halves together. Returns the head
function clampSide(cx, cY, u, k) {
  // Side on to a riser, the pipe standing up the way it does on site: the clamp band round the
  // joint, its lugs out to the right, and the wedge standing in them, fat end up. Each blow from
  // above drives it down through the lugs, along the pipe, until it's home
  const R = (x, y, w, h, f, st) => { mg.beginPath(); mg.rect(cx + x * u, cY + y * u, w * u, h * u); mg.fillStyle = f; mg.fill(); if (st) { mg.strokeStyle = st; mg.stroke(); } };
  mg.lineJoin = 'round'; mg.lineWidth = u * .02;
  R(-.35, -.7, .7, 1.4, '#7d8088', '#15171d');                       // the pipe, up and down
  R(-.4, -.2, .8, .05, '#9a978f'); R(-.4, .15, .8, .05, '#9a978f');  // the two pipe ends' collars
  R(-.48, -.15, .96, .3, '#5d606b', '#c4c0b6');                      // the band round the joint
  R(.48, -.11, .14, .22, '#9a978f', '#c4c0b6');                      // the lugs (one behind the other from here)
  const wx = cx + .55 * u, yf = cY - .28 * u - (1 - k) * .26 * u, yt = yf + .56 * u;
  mg.lineWidth = u * .015; mg.strokeStyle = '#15171d'; mg.fillStyle = '#e4e0d4';
  mg.beginPath(); mg.moveTo(wx - .06 * u, yf); mg.lineTo(wx + .06 * u, yf); mg.lineTo(wx + .025 * u, yt); mg.lineTo(wx - .025 * u, yt); mg.closePath(); mg.fill(); mg.stroke();
  mg.fillStyle = '#15171d'; mg.beginPath(); mg.arc(wx, yt - .07 * u, u * .014, 0, Math.PI * 2); mg.fill();   // its safety-pin hole
  mg.fillStyle = '#c4c0b6'; mg.beginPath(); mg.rect(wx - .085 * u, yf - .06 * u, .17 * u, .06 * u); mg.fill(); mg.stroke();   // the head the hammer hits
  mg.fillStyle = 'rgba(154,151,143,.55)'; mg.fillRect(cx + .48 * u, cY - .11 * u, .14 * u, .22 * u);   // (the lugs' face over the wedge inside them)
  return [wx, yf - .06 * u];
}
// The camera coming down round the clamp, t 0 (looking down the riser from above, as clampEnd)
// .. 1 (level with it, side on, as clampSide). A small 3D model: the pipe along z (up the riser,
// toward you at the start), the clamp band round it at z = 0, its lugs and the wedge on top.
// It tips the pipe up to standing and swings the lugs round to the right; it starts and ends by
// fading from and into the flat drawings so they hand over cleanly
const TURN_MS = 1500;
function clampTurning() { return mkind === 'strike' && clampView === 'side' && performance.now() - povAt < TURN_MS; }
function clampTurn(cx, cy, r, t) {
  const e = t < .5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2;          // (ease in and out)
  const roll = e * Math.PI / 2, pitch = e * Math.PI / 2, s = r * (1 - .15 * e);
  const ox = cx, oy = cy + r * (.14 - .04 * e);
  const P = (x, y, z) => {
    const x1 = x * Math.cos(roll) - y * Math.sin(roll), y1 = x * Math.sin(roll) + y * Math.cos(roll);
    return [ox + x1 * s, oy + (y1 * Math.cos(pitch) - z * Math.sin(pitch)) * s, y1 * Math.sin(pitch) + z * Math.cos(pitch)];
  };
  const hull = (pts) => {
    pts = pts.map(p => [p[0], p[1]]).sort((a, b) => a[0] - b[0] || a[1] - b[1]);
    const cr = (o, a, b) => (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]);
    const lo = [], up = [];
    for (const p of pts) { while (lo.length >= 2 && cr(lo[lo.length - 2], lo[lo.length - 1], p) <= 0) lo.pop(); lo.push(p); }
    for (let i = pts.length - 1; i >= 0; i--) { const p = pts[i]; while (up.length >= 2 && cr(up[up.length - 2], up[up.length - 1], p) <= 0) up.pop(); up.push(p); }
    return lo.slice(0, -1).concat(up.slice(0, -1));
  };
  const poly = (pts, fill, stroke, lw) => { mg.beginPath(); pts.forEach((p, i) => i ? mg.lineTo(p[0], p[1]) : mg.moveTo(p[0], p[1])); mg.closePath(); if (fill) { mg.fillStyle = fill; mg.fill(); } if (stroke) { mg.strokeStyle = stroke; mg.lineWidth = lw; mg.stroke(); } };
  const ring = (R, z) => { const o = []; for (let k = 0; k < 28; k++) { const a = k / 28 * Math.PI * 2; o.push(P(Math.cos(a) * R, Math.sin(a) * R, z)); } return o; };
  const box = (x0, x1, y0, y1, z0, z1) => { const o = []; for (const x of [x0, x1]) for (const y of [y0, y1]) for (const z of [z0, z1]) o.push(P(x, y, z)); return o; };
  const Rp = .35, Rc = .42, T = .06, W = .3, L = .7;
  // (the flat drawings hand over: the end-on one fades out at the start, the side-on one in at the end)
  const fin = Math.max(0, (t - .8) / .2), fout = Math.max(0, 1 - t / .12);
  mg.save(); mg.globalAlpha = 1 - fin;
  // (the pipe below the clamp, and once it's tipping up, the pipe above it, then the clamp over them)
  const seg = (z0, z1) => poly(hull(ring(Rp, z0).concat(ring(Rp, z1))), '#7d8088', '#15171d', r * .015);
  seg(-L, -W / 2);
  if (e > .45) seg(W / 2, L);
  const band = ring(Rc + T, -W / 2).concat(ring(Rc + T, W / 2));
  poly(hull(band), '#5d606b', '#7cd992', r * .022);
  // the lugs and the wedge standing in them, on top
  const lt = -(Rc + T), lh = .14, lw = .13;
  for (const sd of [-1, 1]) poly(hull(box(sd < 0 ? -lw - .005 : .005, sd < 0 ? -.005 : lw + .005, lt - lh, lt, -W / 2 + .04, W / 2 - .04)), '#9a978f', '#c4c0b6', r * .02);
  { // the wedge, along the pipe through both lugs: fat head end at +z (toward you at the start)
    const yc = lt - lh / 2, wz0 = -.14, wz1 = .5, pts = [];
    for (const [z, h] of [[wz0, .025], [wz1, .06]]) for (const x of [-.035, .035]) for (const y of [yc - h, yc + h]) pts.push(P(x, y, z));
    poly(hull(pts), '#e4e0d4', '#15171d', r * .015);
    poly(hull(box(-.06, .06, yc - .08, yc + .08, wz1, wz1 + .05)), '#c4c0b6', '#15171d', r * .015); }
  // (the open end, the concrete in it, while it still faces you)
  if (e < .45) { poly(ring(Rp * .78, L), '#9a9da6'); }
  mg.restore();
  if (fout > 0) { mg.save(); mg.globalAlpha = fout; clampEnd(cx, cy + r * .14, r, 0, ['#7cd992', '#7cd992'], [0, 0], -2 * r * .42 + r * .03); mg.restore(); }
  if (fin > 0) { mg.save(); mg.globalAlpha = fin; clampSide(cx, cy + r * .1, r * .85, 0); mg.restore(); }
  // (a curved arrow down the left, the way the camera's coming down from above to the side)
  mg.strokeStyle = 'rgba(244,242,236,.85)'; mg.lineWidth = r * .04; mg.lineCap = 'round';
  const a0 = Math.PI * 1.17, a1 = Math.PI * 1.45, ar = r * .84;
  mg.beginPath(); mg.arc(cx, cy, ar, a0, a1); mg.stroke();
  const ax = cx + ar * Math.cos(a0), ay = cy + ar * Math.sin(a0), tX = Math.sin(a0), tY = -Math.cos(a0), nX = -tY, nY = tX;
  mg.fillStyle = mg.strokeStyle; mg.beginPath(); mg.moveTo(ax + tX * r * .1, ay + tY * r * .1); mg.lineTo(ax + nX * r * .07, ay + nY * r * .07); mg.lineTo(ax - nX * r * .07, ay - nY * r * .07); mg.closePath(); mg.fill();
}
// The pump, hose, truck bay, slump and boom truck jobs: each gets its own picture of the real
// thing, picked from the step's own words. False when the step isn't one of these.
let jobTilt = 0, coilShow = 0, lastMM = -1, valveVb = '', valveA0 = 0;
function jobPg() { return now && typeof now.prog === 'number' && now.prog > 0 ? Math.min(1, now.prog) : 0; }
function hopper(x, y, s, fill) {
  // a pump's hopper side on: the box tapering down, its grate across the top
  mg.fillStyle = '#5d606b'; mg.beginPath(); mg.moveTo(x - s * .42, y); mg.lineTo(x + s * .42, y); mg.lineTo(x + s * .26, y + s * .36); mg.lineTo(x - s * .26, y + s * .36); mg.closePath(); mg.fill();
  if (fill > 0) { mg.save(); mg.beginPath(); mg.moveTo(x - s * .42, y); mg.lineTo(x + s * .42, y); mg.lineTo(x + s * .26, y + s * .36); mg.lineTo(x - s * .26, y + s * .36); mg.closePath(); mg.clip();
    mg.fillStyle = fill > 1 ? '#a0d2ff' : '#9a9da6'; const k = Math.min(1, fill > 1 ? fill - 1 : fill); mg.fillRect(x - s * .5, y + s * .36 * (1 - k * .8), s, s * .4); mg.restore(); }
  mg.strokeStyle = '#c4c0b6'; mg.lineWidth = s * .025; mg.beginPath();
  for (let i = -3; i <= 3; i++) { mg.moveTo(x + i * s * .12, y - s * .01); mg.lineTo(x + i * s * .12, y + s * .03); }
  mg.moveTo(x - s * .44, y); mg.lineTo(x + s * .44, y); mg.stroke();
}
function gloves(lx, cx, cy, r) {
  // HAUL's two hands on a rope or hose: the next to pull is lit and bigger, and its half of the pad lights
  const next = hlast === -1 ? 1 : -1;
  mg.save(); mg.beginPath(); mg.arc(cx, cy, r * .9, 0, Math.PI * 2); mg.clip();
  mg.fillStyle = 'rgba(255,210,63,.1)'; mg.fillRect(next < 0 ? cx - r : cx, cy - r, r, r * 2); mg.restore();
  for (const side of [-1, 1]) {
    const hp = Object.values(hptr).find(q => q.side === side && q.cur);
    const gy = hp && !hp.done ? cy - r * .05 + Math.min(r * .5, hp.cur - hp.y) : (side === next ? cy - r * .1 : cy + r * .3);
    const big = side === next ? 1.3 : 1, gx = lx + side * r * .07;
    mg.fillStyle = side === next ? '#ffd23f' : '#c4c0b6';
    mg.beginPath(); mg.ellipse(gx, gy, r * .075 * big, r * .1 * big, 0, 0, Math.PI * 2); mg.fill();
    if (side === next) { mg.strokeStyle = '#fff'; mg.lineWidth = r * .022; mg.stroke(); }
  }
  marrow(cx + next * r * .55, cy - r * .3, cx + next * r * .55, cy + r * .45);
  if (!Object.keys(hptr).length) ghost([cx + next * r * .38, cy - r * .25, cx + next * r * .38, cy + r * .35]);
}
function lever(x, y, r, ang, on) {
  // a hydraulic valve-bank lever: its block, and the handle on its pivot (big: it's what your thumb works)
  mg.fillStyle = '#3a3d47'; mg.fillRect(x - r * .14, y - r * .06, r * .28, r * .18);
  mg.save(); mg.translate(x, y); mg.rotate(ang);
  mg.strokeStyle = on ? '#ffd23f' : '#c4c0b6'; mg.lineWidth = r * .07; mg.lineCap = 'round';
  mg.beginPath(); mg.moveTo(0, 0); mg.lineTo(0, -r * .4); mg.stroke();
  // (the knob: knurled, so it reads by its shape, not its colour)
  mg.fillStyle = on ? '#ffd23f' : '#e4e0d4'; mg.beginPath(); mg.arc(0, -r * .44, r * .09, 0, Math.PI * 2); mg.fill();
  mg.strokeStyle = '#15171d'; mg.lineWidth = r * .015; for (let i = -2; i <= 2; i++) { mg.beginPath(); mg.moveTo(i * r * .03, -r * .52); mg.lineTo(i * r * .03, -r * .36); mg.stroke(); }
  mg.restore();
}
// a bigger arrowhead for a curved arrow's end
function arcHead(x, y, a, r) {
  mg.fillStyle = 'rgba(255,210,63,.95)'; const L = r * .14;
  mg.beginPath(); mg.moveTo(x + Math.cos(a) * L, y + Math.sin(a) * L); mg.lineTo(x + Math.cos(a + 2.4) * L, y + Math.sin(a + 2.4) * L); mg.lineTo(x + Math.cos(a - 2.4) * L, y + Math.sin(a - 2.4) * L); mg.closePath(); mg.fill();
}
// the job's beats: a third, two thirds, done. Each one ticks, buzzes and throws a few sparks,
// so a long hold has a rhythm like the hammer's blows
let jobBeatK = 0, jobBeatV = '';
function jobBeats(pg) {
  const v = vb(); if (v !== jobBeatV) { jobBeatV = v; jobBeatK = Math.floor(pg * 3); return; }
  const k = Math.floor(Math.min(.999, pg) * 3);
  if (k > jobBeatK) { jobBeatK = k; beat(); shake(3); snd('tick'); buzz(BUZZ.press);
    const [x, y, rr] = mcenter(); for (let i = 0; i < 6; i++) { const a = -Math.PI / 2 + (i - 2.5) * .45; parts.push({x: x + Math.cos(a) * rr * .92, y: y + Math.sin(a) * rr * .92, vx: Math.cos(a) * 90, vy: Math.sin(a) * 90, life: 0, max: .35, size: 5, rot: 0}); } }
  else if (k < jobBeatK) jobBeatK = k;
}
// the word over the pad during a job (the ticket names it; this says which beat you're in)
function jobLabel() {
  const v = vb(), pg = jobPg(), on = holdOn();
  if (mkind === 'push' && /waste/.test(v)) return on ? (jobTilt > .45 ? 'IN IT GOES' : 'UNDER THE DOOR') : '';
  if (mkind === 'push' && /bucket/.test(v)) return on ? (jobTilt > .45 ? 'POURING' : 'TIP IT') : '';
  if (mkind === 'push' && /tip|bag/.test(v)) return on ? (jobTilt > .45 ? 'RUNNING THROUGH' : 'ONTO THE GRATE') : '';
  if (mkind === 'push' && /sponge|ball/.test(v)) return mdown ? (pushShow > .5 ? 'NEARLY IN' : 'SQUEEZE IT IN') : '';
  if (mkind === 'push' && /boom/.test(v)) return on ? 'BOOM GOING UP' : '';
  if (mkind === 'pull' && /boom/.test(v)) return on ? 'FOLDING' : '';
  if (mkind === 'pull' && /outrigger/.test(v)) return on ? (pg < .6 ? 'LEG OUT' : 'JACK DOWN') : '';
  if (mkind === 'pull' && /measur/.test(v)) return mdown ? 'DOWN TO THE TOP' : '';
  if (mkind === 'twist' && /water|valve|tap|blow|tank/.test(v)) return mdown && pg < 1 ? (/blow|tank/.test(v) ? 'BACK TO THE TANK' : 'WATER ON') : '';
  if (mkind === 'pinch' && /hose/.test(v)) return Object.keys(tptr).length >= 2 && pinchK < .95 ? 'FOLD IT RIGHT OVER' : '';
  if (mkind === 'wave' && /truck in/.test(v)) return on ? 'COME ON BACK' : '';
  if (mkind === 'stab' && /hose/.test(v)) return stabbed ? '' : (now && now.prog >= 0 && now.prog < .97 ? 'WAIT FOR IT…' : 'NOW!');
  if (mkind === 'wave' && /spray/.test(v)) return on ? 'COAT IT ALL' : '';
  if (mkind === 'clip' && /send it up/.test(v)) return csnap ? 'UP SHE GOES' : (cthread >= 1 ? 'LATCH IT' : '');
  return null;
}
function tipArrow(px, py, r) {
  // a gold arc from beside the bag up and over the hopper: the way it tips (push up)
  const ax = px - r * .1, ay = py - r * .05, R = r * .5, a0 = Math.PI * .95, a1 = Math.PI * 1.55;
  mg.strokeStyle = 'rgba(255,210,63,.9)'; mg.lineWidth = r * .06; mg.lineCap = 'round';
  mg.beginPath(); mg.arc(ax, ay, R, a0, a1); mg.stroke();
  const ex = ax + Math.cos(a1) * R, ey = ay + Math.sin(a1) * R;
  arcHead(ex, ey, a1 + Math.PI / 2, r);
}
function drawJob(cx, cy, r, w, h) {
  const v = vb(), pr = mpad.getBoundingClientRect(), tn = performance.now(), pg = jobPg();
  const fy = mdown ? Math.max(-r * .55, Math.min(r * .55, myNow - my0)) : 0;
  if (/^(push|pull|twist|wave|haul)$/.test(mkind) && /tip|bucket|bag|sponge|ball|boom|outrigger|water|valve|tank|truck in|spray|coil/.test(v)) jobBeats(pg);
  if (mkind === 'push' && /tyre/.test(v)) {
    // a recovery board from above: it slides up under the dug out tyre as you push
    pushShow += (Math.max(pg, mdown ? Math.max(0, Math.min(.12, -fy / r)) : 0) - pushShow) * .18;
    const bw = r * .46, bh = r * .95, bx = cx - r * .12, by = cy - r * .02 - pushShow * r * .42;
    mg.fillStyle = holdOn() ? '#ff9a2e' : '#e8761a';
    mg.beginPath(); mg.moveTo(bx - bw * .5, by); mg.lineTo(bx + bw * .5, by); mg.lineTo(bx + bw * .42, by + bh * .5); mg.lineTo(bx + bw * .5, by + bh); mg.lineTo(bx - bw * .5, by + bh); mg.lineTo(bx - bw * .42, by + bh * .5); mg.closePath(); mg.fill();
    mg.strokeStyle = '#7a3a08'; mg.lineWidth = r * .03; mg.lineJoin = 'round';
    for (let i = 1; i < 6; i++) { const y = by + bh * i / 6; mg.beginPath(); mg.moveTo(bx - bw * .34, y); mg.lineTo(bx - bw * .11, y - r * .06); mg.lineTo(bx + bw * .11, y); mg.lineTo(bx + bw * .34, y - r * .06); mg.stroke(); }
    // (the tyre sits over it: its tread, seen from above)
    const tw = r * .42, th = r * .62, ty = cy - r * .72;
    mg.fillStyle = '#4a4d57'; mg.beginPath(); mg.roundRect(bx - tw / 2, ty, tw, th, r * .1); mg.fill();
    mg.strokeStyle = '#8a8f98'; mg.lineWidth = r * .03;
    for (let i = 1; i < 6; i++) { const y = ty + th * i / 6; mg.beginPath(); mg.moveTo(bx - tw * .4, y); mg.lineTo(bx, y - r * .05); mg.lineTo(bx + tw * .4, y); mg.stroke(); }
    if (pg < .97) { marrow(cx + r * .52, cy + r * .5, cx + r * .52, cy - r * .3); if (!mdown) ghost([cx + r * .28, cy + r * .45, cx + r * .28, cy - r * .15]); }
    return true;
  }
  if (mkind === 'push' && /waste/.test(v)) {
    // the waste bag held up under the hopper, then its door drops open and what's left in the
    // hopper falls into the bag. Push up and hold: the bag goes up under the door, then it opens
    const on = holdOn();
    pushShow += (pg - pushShow) * .18;
    const live = mdown ? Math.max(0, Math.min(1, -fy / (r * .5))) : 0;
    jobTilt += (Math.max(live * .6, Math.min(1, pg * 1.6)) - jobTilt) * .2;
    const s = r * 1.1, hx = cx + r * .05, hy = cy - r * .55, dY = hy + s * .36, dw = s * .52;
    const up = Math.min(1, jobTilt / .45), door = Math.max(0, Math.min(1, (jobTilt - .45) / .3)), left = .4 * (1 - pushShow);
    hopper(hx, hy, s, left);
    // (the door: hinged at its left end, swinging down)
    const da = door * Math.PI * .45;
    mg.strokeStyle = '#c4c0b6'; mg.lineWidth = r * .045; mg.lineCap = 'round';
    mg.beginPath(); mg.moveTo(hx - dw / 2, dY); mg.lineTo(hx - dw / 2 + Math.cos(da) * dw, dY + Math.sin(da) * dw); mg.stroke();
    mg.fillStyle = '#f4f2ec'; mg.beginPath(); mg.arc(hx - dw / 2, dY, r * .03, 0, Math.PI * 2); mg.fill();
    // the bag: a woven sack, open mouth up, rising from your hands to under the door
    const bw = r * .5, bh = r * .5, bTop = cy + r * .5 - up * (cy + r * .5 - (dY + r * .08)), fillK = Math.min(1, pushShow * 1.1);
    mg.fillStyle = on ? '#ffd23f' : '#e4e0d4';
    mg.beginPath(); mg.moveTo(hx - bw * .5, bTop); mg.lineTo(hx + bw * .5, bTop); mg.lineTo(hx + bw * .45, bTop + bh); mg.lineTo(hx - bw * .45, bTop + bh); mg.closePath(); mg.fill();
    mg.strokeStyle = '#15171d'; mg.lineWidth = r * .02; mg.stroke();
    mg.strokeStyle = 'rgba(21,23,29,.25)'; mg.lineWidth = r * .01; for (let y = bTop + r * .06; y < bTop + bh; y += r * .06) { mg.beginPath(); mg.moveTo(hx - bw * .46, y); mg.lineTo(hx + bw * .46, y); mg.stroke(); }
    if (fillK > 0) { mg.fillStyle = '#5d606b'; mg.fillRect(hx - bw * .43, bTop + bh * (1 - fillK * .8), bw * .86, bh * fillK * .8 - r * .01); }
    // (the leftovers falling out of the open door into the bag)
    if (door > .5 && pg < .97) { mg.fillStyle = '#5d606b'; for (let i = 0; i < 6; i++) { const ph = (tn / 450 + i / 6) % 1; mg.beginPath(); mg.arc(hx - dw * .2 + Math.sin(i * 2.3) * dw * .25, dY + ph * (bTop + bh * .5 - dY), r * .035, 0, Math.PI * 2); mg.fill(); } }
    if (pg < .97) { marrow(hx + bw * .75, cy + r * .55, hx + bw * .75, dY + r * .1); if (!mdown) ghost([cx - r * .35, cy + r * .4, cx - r * .35, cy - r * .2]); }
    return true;
  }
  if (mkind === 'push' && /tip|bag/.test(v) && !/bucket/.test(v)) {
    // the slurry bag lifted onto the hopper's grate: the bars split it and the slurry runs
    // through into the hopper. Push up and hold: up and over onto the grate, then it empties
    const on = holdOn();
    pushShow += (pg - pushShow) * .18;
    const live = mdown ? Math.max(0, Math.min(1, -fy / (r * .5))) : 0;
    jobTilt += (Math.max(live * .6, Math.min(1, pg * 1.6)) - jobTilt) * .2;
    const s = r * 1.1, hx = cx + r * .2, hy = cy + r * .22, land = Math.min(1, jobTilt / .45);
    hopper(hx, hy, s, pushShow);
    // (up from your hands in an arc, turning to lie flat on the grate; it sags as it empties)
    const sx0 = hx - r * .7, sy0 = hy + r * .1, sx1 = hx, sy1 = hy - r * .13;
    const bx = sx0 + (sx1 - sx0) * land, by = sy0 + (sy1 - sy0) * land - Math.sin(land * Math.PI) * r * .35;
    const sag = land >= 1 ? 1 - .65 * pushShow : 1, w = r * .28 * sag, h = r * .38;
    mg.save(); mg.translate(bx, by + (land >= 1 ? r * .14 * (1 - sag) : 0)); mg.rotate(land * Math.PI / 2);
    mg.fillStyle = on ? '#ffd23f' : '#b8b2a4'; mg.fillRect(-w / 2, -h / 2, w, h);
    mg.strokeStyle = '#15171d'; mg.lineWidth = r * .02; mg.strokeRect(-w / 2, -h / 2, w, h);
    if (sag > .55) { mg.fillStyle = '#7d8088'; mg.fillRect(-w * .3, -h * .3, w * .6, h * .2); }
    // (split along its underside on the bars)
    if (land >= 1 && (on || pg > 0)) { mg.strokeStyle = '#15171d'; mg.lineWidth = r * .025; mg.beginPath(); for (let i = 0; i <= 6; i++) mg.lineTo(-w / 2 + (i % 2) * r * .04, -h * .4 + i * h * .8 / 6); mg.stroke(); }
    mg.restore();
    // (the slurry running through between the bars)
    if (land >= 1 && on && pg < .97) { mg.fillStyle = '#9a9da6'; for (let i = -2; i <= 1; i++) for (let j = 0; j < 2; j++) { const ph = (tn / 400 + j * .5 + i * .13) % 1; mg.beginPath(); mg.ellipse(hx + (i + .5) * s * .12, hy + r * .04 + ph * s * .25, r * .025, r * .04, 0, 0, Math.PI * 2); mg.fill(); } }
    if (pg < .97 && land < 1) { tipArrow(hx - r * .32, hy - r * .02, r); if (!mdown) ghost([cx - r * .35, cy + r * .4, cx - r * .35, cy - r * .2]); }
    return true;
  }
  if (mkind === 'push' && /bucket/.test(v)) {
    // tipping two buckets of soapy water into the hopper. Push up and hold: each tips over the
    // grate and empties; the hopper fills
    const on = holdOn(), two = /two buckets/.test(v), half = two ? (pg < .5 ? pg * 2 : (pg - .5) * 2) : pg;
    pushShow += (pg - pushShow) * .18;
    const live = mdown ? Math.max(0, Math.min(1, -fy / (r * .5))) : 0;
    jobTilt += (Math.max(live * .6, Math.min(1, half * 1.6)) - jobTilt) * .2;
    const hx = cx + r * .2, hy = cy + r * .22, bucket = /bucket/.test(v), water = bucket;
    hopper(hx, hy, r * 1.1, (water ? 1 : 0) + pushShow);
    // (two buckets: a pip each)
    if (two) pips(2, pg >= .5 ? (pg >= .97 ? 2 : 1) : 0, cx - r * .45, cy - r * .7, r);
    const px = hx - r * .32, py = hy - r * .02;
    mg.save(); mg.translate(px, py); mg.rotate(jobTilt * 2.1);
    if (bucket) {
      mg.fillStyle = on ? '#ffd23f' : '#e4e0d4'; mg.beginPath(); mg.moveTo(-r * .3, -r * .34); mg.lineTo(-r * .02, -r * .34); mg.lineTo(-r * .05, 0); mg.lineTo(-r * .27, 0); mg.closePath(); mg.fill();
      mg.strokeStyle = '#15171d'; mg.lineWidth = r * .02; mg.stroke();
      mg.strokeStyle = '#9a978f'; mg.beginPath(); mg.arc(-r * .16, -r * .34, r * .15, Math.PI, 0); mg.stroke();
      if (jobTilt < .4) { mg.fillStyle = '#a0d2ff'; mg.fillRect(-r * .28, -r * .32, r * .24, r * .04); }
    } else {
      const ink = /waste/.test(v) ? '#8a8f98' : '#b8b2a4';
      mg.fillStyle = on ? '#ffd23f' : ink; mg.fillRect(-r * .3, -r * .38, r * .28, r * .38);
      mg.strokeStyle = '#15171d'; mg.lineWidth = r * .02; mg.strokeRect(-r * .3, -r * .38, r * .28, r * .38);
      mg.beginPath(); mg.moveTo(-r * .3, -r * .3); mg.lineTo(-r * .02, -r * .3); mg.stroke();
      if (!/waste/.test(v)) { mg.fillStyle = '#7d8088'; mg.fillRect(-r * .26, -r * .2, r * .2, r * .07); }
      else { mg.strokeStyle = '#f4f2ec'; mg.lineWidth = r * .03; mg.beginPath(); mg.moveTo(-r * .2, -r * .38); mg.lineTo(-r * .16, -r * .46); mg.lineTo(-r * .12, -r * .38); mg.stroke(); }
    }
    mg.restore();
    // (what's in it pours out once it's past half way over)
    if (on && jobTilt > .45) {
      const sx = px + r * .2, sy = py - r * .02, c = water ? 'rgba(160,210,255,.9)' : (/waste/.test(v) ? '#5d606b' : '#9a9da6');
      mg.strokeStyle = c; mg.lineWidth = r * .07; mg.lineCap = 'round';
      mg.beginPath(); mg.moveTo(sx, sy); mg.quadraticCurveTo(sx + r * .12, sy + r * .05, sx + r * .14, hy + r * .1); mg.stroke();
      if (water) { mg.fillStyle = '#f4f2ec'; for (let i = 0; i < 5; i++) { const ph = (tn / 500 + i / 5) % 1; mg.globalAlpha = 1 - ph; mg.beginPath(); mg.arc(sx + r * (.1 + Math.sin(i * 3) * .1), hy + r * .05 - ph * r * .15, r * .025, 0, Math.PI * 2); mg.fill(); } mg.globalAlpha = 1; }
    }
    if (pg < .97) { tipArrow(px, py, r); if (!mdown) ghost([cx - r * .35, cy + r * .4, cx - r * .35, cy - r * .2]); }
    return true;
  }
  if (mkind === 'push' && /sponge|ball/.test(v)) {
    // the sponge ball pushed up into the pipe's open mouth: it squashes going in and disappears up it
    const on = holdOn(), end = /end hose/.test(v);
    pushShow += (pg - pushShow) * .2;
    const mx = cx, my = cy - r * .12, pw = r * (end ? .2 : .24);
    // the pipe (or the rubber end hose) hanging down, its open mouth
    mg.fillStyle = end ? '#2b2e36' : '#9a978f'; mg.fillRect(mx - pw, cy - r * .9, pw * 2, my - (cy - r * .9));
    mg.strokeStyle = end ? '#5d606b' : '#c4c0b6'; mg.lineWidth = r * .03; mg.strokeRect(mx - pw, cy - r * .9, pw * 2, my - (cy - r * .9));
    if (end) { mg.lineWidth = r * .015; for (let y = cy - r * .85; y < my - r * .16; y += r * .06) { mg.beginPath(); mg.moveTo(mx - pw, y); mg.quadraticCurveTo(mx, y + r * .025, mx + pw, y); mg.stroke(); } }   // (the rubber hose's ribs)
    if (end) { mg.fillStyle = '#9a978f'; mg.fillRect(mx - pw * 1.15, my - r * .14, pw * 2.3, r * .1); mg.strokeStyle = '#5d606b'; mg.lineWidth = r * .015; mg.beginPath(); mg.moveTo(mx - pw * .5, my - r * .14); mg.lineTo(mx - pw * .5, my - r * .04); mg.moveTo(mx + pw * .5, my - r * .14); mg.lineTo(mx + pw * .5, my - r * .04); mg.stroke(); }   // (the end hose's coupling)
    mg.fillStyle = '#15171d'; mg.beginPath(); mg.ellipse(mx, my, pw * .9, r * .05, 0, 0, Math.PI * 2); mg.fill();
    mg.strokeStyle = 'rgba(255,210,63,.8)'; mg.setLineDash([r * .05, r * .04]); mg.beginPath(); mg.ellipse(mx, my, pw * 1.1, r * .07, 0, 0, Math.PI * 2); mg.stroke(); mg.setLineDash([]);
    // the ball: up from your hand, squeezing to fit the bore
    const k = Math.max(pushShow, mdown ? Math.max(0, Math.min(.35, -fy / (r * 1.4))) : 0);
    const by = cy + r * .45 - k * (cy + r * .45 - my) * 1.15, sq = by < my + r * .2 ? Math.max(.55, (by - my + r * .1) / (r * .3) * .45 + .55) : 1;
    if (by > my - r * .25) {
      mg.save(); mg.beginPath(); mg.rect(cx - r, my, r * 2, r * 2); mg.clip();
      mg.fillStyle = end ? '#f0a9b5' : '#e8b07a'; mg.beginPath(); mg.ellipse(mx, by, r * .22 * sq, r * .22 / Math.max(.6, sq), 0, 0, Math.PI * 2); mg.fill();
      if (on) { mg.strokeStyle = '#fff'; mg.lineWidth = r * .025; mg.stroke(); }
      mg.fillStyle = 'rgba(138,109,59,.6)'; for (let i = 0; i < 7; i++) { mg.beginPath(); mg.arc(mx + Math.cos(i * 2.4) * r * .12 * sq, by + Math.sin(i * 2.4) * r * .12, r * .02, 0, Math.PI * 2); mg.fill(); }
      mg.restore();
    }
    if (pg < .97) { marrow(cx + r * .6, cy + r * .5, cx + r * .6, cy - r * .3); if (!mdown) ghost([cx, cy + r * .5, cx, cy + r * .05]); }
    return true;
  }
  if (mkind === 'wave' && /spray/.test(v)) {
    // the hopper's steel from above, misted with oil and diesel so the concrete won't stick:
    // the wand plays side to side and the steel turns glossy where it lands
    const on = holdOn(), sx = mdown ? Math.max(-r * .5, Math.min(r * .5, mxNow - pr.left - w / 2)) : Math.sin(tn / 500) * r * .3;
    mg.fillStyle = '#5d606b'; mg.beginPath(); mg.moveTo(cx - r * .5, cy - r * .35); mg.lineTo(cx + r * .5, cy - r * .35); mg.lineTo(cx + r * .25, cy + r * .15); mg.lineTo(cx - r * .25, cy + r * .15); mg.closePath(); mg.fill();
    mg.fillStyle = 'rgba(214,168,74,.5)'; for (let i = 0; i < 5; i++) { const gx = cx - r * .36 + i * r * .18; mg.globalAlpha = Math.max(0, Math.min(1, pg * 1.3 - i * .12)); mg.fillRect(gx, cy - r * .31, r * .14, r * .4); } mg.globalAlpha = 1;
    mg.strokeStyle = '#c4c0b6'; mg.lineWidth = r * .02; mg.beginPath(); for (let i = -4; i <= 4; i++) { mg.moveTo(cx + i * r * .11, cy - r * .35); mg.lineTo(cx + i * r * .06, cy + r * .15); } mg.stroke();
    // the wand in your hand at the bottom and its fan of mist
    const nx = cx + sx * .3, ny = cy + r * .48, hx = cx + sx * .9, hy = cy - r * .12;
    mg.strokeStyle = '#c9a96b'; mg.lineWidth = r * .04; mg.lineCap = 'round'; mg.beginPath(); mg.moveTo(nx, ny + r * .2); mg.lineTo(nx, ny); mg.stroke();
    mg.fillStyle = '#ff7a1a'; mg.fillRect(nx - r * .035, ny + r * .12, r * .07, r * .1);
    if (on) { mg.fillStyle = 'rgba(234,200,120,.75)'; for (let i = 0; i < 14; i++) { const t = ((tn / 300) + i / 14) % 1, s = (i % 7 - 3) / 3; mg.beginPath(); mg.arc(nx + (hx - nx) * t + s * t * r * .2, ny + (hy - ny) * t, r * (.012 + t * .02), 0, Math.PI * 2); mg.fill(); } }
    marrow(cx - r * .5, cy + r * .72, cx + r * .5, cy + r * .72, true);
    if (!mdown) ghost([cx - r * .3, cy + r * .3, cx + r * .3, cy + r * .3], true);
    return true;
  }
  if (mkind === 'wave' && /truck in/.test(v)) {
    // calling the next truck in off the street: your arm waves over your head, side to side, and
    // the agitator rolls in toward the bay while you keep it going
    const on = holdOn(), roadY = cy + r * .42;
    mg.fillStyle = '#3a3d47'; mg.fillRect(cx - r, roadY, r * 2, r * .08);
    mg.strokeStyle = 'rgba(255,210,63,.85)'; mg.lineWidth = r * .03; mg.setLineDash([r * .06, r * .05]); mg.beginPath(); mg.moveTo(cx + r * .2, roadY - r * .4); mg.lineTo(cx + r * .2, roadY); mg.stroke(); mg.setLineDash([]);
    const k = Math.min(1, pg), tx = cx - r * .55 + k * r * .35;
    // (side on, backing in drum first: the drum and its chute lead, the cab trails)
    mg.save(); mg.translate(tx, 0); mg.scale(-1, 1); mg.translate(-tx, 0);
    mg.fillStyle = '#2b2e36'; for (const wx of [-.3, -.12, .2]) { mg.beginPath(); mg.arc(tx + r * wx, roadY - r * .05, r * .06, 0, Math.PI * 2); mg.fill(); }
    mg.fillStyle = '#5d606b'; mg.fillRect(tx - r * .4, roadY - r * .14, r * .7, r * .06);
    mg.fillStyle = '#e4e0d4'; mg.beginPath(); mg.ellipse(tx - r * .14, roadY - r * .26, r * .25, r * .14, -.25, 0, Math.PI * 2); mg.fill();
    mg.strokeStyle = '#9a978f'; mg.lineWidth = r * .02; for (let i = 0; i < 3; i++) { const q = (tn / 400 + i / 3) % 1; mg.beginPath(); mg.moveTo(tx - r * .34 + q * r * .4, roadY - r * .38 + q * r * .08); mg.lineTo(tx - r * .3 + q * r * .4, roadY - r * .14); mg.stroke(); }
    mg.fillStyle = '#f4f2ec'; mg.fillRect(tx + r * .14, roadY - r * .34, r * .18, r * .22);
    mg.fillStyle = '#3a3d47'; mg.fillRect(tx + r * .22, roadY - r * .3, r * .08, r * .08);
    mg.fillStyle = '#7d8088'; mg.beginPath(); mg.moveTo(tx - r * .38, roadY - r * .2); mg.lineTo(tx - r * .5, roadY - r * .1); mg.lineTo(tx - r * .44, roadY - r * .08); mg.closePath(); mg.fill();   // (the chute)
    mg.restore();
    // your hand up where the driver sees it in his mirror, palm toward you, beckoning: come on in
    const gx = cx + r * .5, gy = cy - r * .35, curl = mdown ? Math.max(0, Math.min(1, (myNow - my0) / (r * .4))) : (Math.sin(tn / 300) + 1) / 2;
    mg.fillStyle = on ? '#ffd23f' : '#f4f2ec';
    mg.beginPath(); mg.ellipse(gx, gy, r * .1, r * .075, 0, 0, Math.PI * 2); mg.fill();
    for (let q = 0; q < 4; q++) { const fl = r * (.12 - curl * .07); mg.fillRect(gx - r * .075 + q * r * .05 - r * .018, gy - r * .05 - fl, r * .036, fl); }
    mg.fillRect(gx - r * .03, gy + r * .05, r * .06, r * .2);
    marrow(cx + r * .75, cy - r * .55, cx + r * .75, cy + r * .1);
    if (!mdown) ghost([cx + r * .3, cy - r * .5, cx + r * .3, cy - r * .05], true, 700);
    return true;
  }
  if (mkind === 'twist' && /water|valve|tap|drain/.test(v)) {
    // a ball valve from above, on the pipe: its lever lies across the pipe when shut, and a
    // quarter turn (anticlockwise) lays it along the pipe and the water runs
    if (valveVb !== v) { valveVb = v; valveA0 = nutAng; }
    const turned = Math.max(0, Math.min(1, (nutAng - valveA0) * mdir / (Math.PI / 2))), k = Math.max(pg, turned);
    const back = /blow|tank|drain/.test(v), fd = back ? -1 : 1, py = cy + r * .05;
    // where the water goes: into the hopper on the right (water in), or back along the line to the
    // settling tank on the left (blow it back); chevrons run along the pipe while it flows
    mg.fillStyle = '#7d8088'; mg.fillRect(cx - r * .8, py - r * .08, r * 1.6, r * .16);
    if (back) { mg.fillStyle = '#5d606b'; mg.fillRect(cx - r * .9, py - r * .3, r * .22, r * .6); mg.fillStyle = '#2f6fd0'; mg.fillRect(cx - r * .88, py + r * .28 - r * .56 * Math.max(.15, pg), r * .18, r * .56 * Math.max(.15, pg)); }
    else { mg.fillStyle = '#5d606b'; mg.beginPath(); mg.moveTo(cx + r * .62, py - r * .22); mg.lineTo(cx + r * .92, py - r * .22); mg.lineTo(cx + r * .86, py + r * .12); mg.lineTo(cx + r * .68, py + r * .12); mg.closePath(); mg.fill();
      mg.fillStyle = '#2f6fd0'; mg.fillRect(cx + r * .69, py + r * .1 - r * .28 * Math.max(.15, pg), r * .16, r * .28 * Math.max(.15, pg)); }
    if (k > .9 || pg > 0) { mg.strokeStyle = 'rgba(160,210,255,.95)'; mg.lineWidth = r * .03; for (let i = 0; i < 5; i++) { const ph = ((tn / 600) + i / 5) % 1, x = cx + fd * (-r * .6 + ph * r * 1.2); if (Math.abs(x - cx) < r * .2) continue; mg.beginPath(); mg.moveTo(x - fd * r * .04, py - r * .05); mg.lineTo(x + fd * r * .02, py); mg.lineTo(x - fd * r * .04, py + r * .05); mg.stroke(); } }
    // the valve body: a square block with its two ends screwed onto the pipe
    mg.fillStyle = '#c9a96b'; mg.fillRect(cx - r * .22, py - r * .13, r * .44, r * .26);
    mg.strokeStyle = '#15171d'; mg.lineWidth = r * .015; mg.strokeRect(cx - r * .22, py - r * .13, r * .44, r * .26);
    // the gold quarter arc: from across the pipe round to along it, the way it goes
    const a0 = -Math.PI / 2, a1 = a0 + mdir * Math.PI / 2, ar = r * .72;
    mg.strokeStyle = 'rgba(255,210,63,.9)'; mg.lineWidth = r * .07; mg.lineCap = 'round';
    mg.beginPath(); mg.arc(cx, py, ar, Math.min(a0, a1), Math.max(a0, a1)); mg.stroke();
    if (k < 1) arcHead(cx + Math.cos(a1) * ar, py + Math.sin(a1) * ar, a1 + mdir * Math.PI / 2, r);
    // the lever: flat bar from the stem, its grip at the end
    const la = a0 + mdir * k * Math.PI / 2, L = r * .6, on = mdown && k < 1;
    mg.save(); mg.translate(cx, py); mg.rotate(la);
    mg.fillStyle = '#c4c0b6'; mg.fillRect(-r * .04, -r * .05, L * .55, r * .1);
    mg.fillStyle = on ? '#ffd23f' : '#ff7a1a'; mg.fillRect(L * .5, -r * .065, L * .5, r * .13);
    mg.strokeStyle = '#15171d'; mg.lineWidth = r * .015; mg.strokeRect(L * .5, -r * .065, L * .5, r * .13);
    mg.restore();
    mg.fillStyle = '#5d606b'; mg.beginPath(); mg.arc(cx, py, r * .07, 0, Math.PI * 2); mg.fill();
    mg.fillStyle = '#f4f2ec'; mg.beginPath(); mg.arc(cx, py, r * .03, 0, Math.PI * 2); mg.fill();
    if (!mdown && k < 1) { const t = (tn / 1400) % 1, a = a0 + mdir * t * Math.PI / 2; ghost([cx + Math.cos(a) * L * .8, py + Math.sin(a) * L * .8, cx + Math.cos(a) * L * .8, py + Math.sin(a) * L * .8], true); }
    return true;
  }
  if (mkind === 'pinch' && /hose/.test(v)) {
    // the rubber end hose side on, still full of concrete: two thumbs fold its end back over on
    // itself, a kink, so nothing drips when it's moved
    const on = Object.keys(tptr).length >= 2, k = Math.min(1, pinchK), hy = cy + r * .12, fx = cx + r * .12, hw = r * .14;
    const tube = (x1, y1, x2, y2, c, lw) => { mg.strokeStyle = c; mg.lineWidth = lw; mg.lineCap = 'round'; mg.beginPath(); mg.moveTo(x1, y1); mg.lineTo(x2, y2); mg.stroke(); };
    tube(cx - r * .8, hy, fx, hy, '#9a978f', hw + r * .04); tube(cx - r * .8, hy, fx, hy, '#2b2e36', hw);
    // (the end, swung back over by k: straight out at the start, flat back on top when kinked)
    const a = -Math.PI * k, L = r * .5, ex = fx + Math.cos(a) * L, ey = hy - hw * .9 * k + Math.sin(a) * L * (1 - k) * .6;
    tube(fx, hy - hw * .45 * k, ex, ey, on ? '#ffd23f' : '#9a978f', hw + r * .04); tube(fx, hy - hw * .45 * k, ex, ey, '#2b2e36', hw * (1 - k * .3));
    mg.fillStyle = on ? '#ffd23f' : '#c4c0b6'; mg.beginPath(); mg.arc(fx, hy - hw * .2 * k, hw * .55, 0, Math.PI * 2); mg.fill();
    if (k < .9) { mg.fillStyle = '#9a9da6'; mg.beginPath(); mg.arc(ex + Math.cos(a) * r * .04, ey + r * .02, r * .045, 0, Math.PI * 2); mg.fill();
      const ph = (tn / 600) % 1; mg.globalAlpha = 1 - ph; mg.beginPath(); mg.arc(ex, ey + r * .08 + ph * r * .25, r * .03, 0, Math.PI * 2); mg.fill(); mg.globalAlpha = 1; }
    // the two thumbs: one holds the hose, the other brings the end over to meet it
    for (const tx2 of [cx - r * .45, ex]) { mg.fillStyle = on ? '#ffd23f' : '#c4c0b6'; mg.beginPath(); mg.ellipse(tx2, (tx2 === ex ? ey : hy) - hw * 1.1, r * .07, r * .09, 0, 0, Math.PI * 2); mg.fill(); }
    const ly = cy - r * .62;
    if (k < 1) { marrow(cx - r * .8, ly, cx - r * .45, ly); marrow(cx + r * .8, ly, cx + r * .45, ly); }
    if (!on && k < 1) { ghost([cx - r * .7, cy - r * .25, cx - r * .27, cy - r * .25]); ghost([cx + r * .7, cy - r * .25, cx + r * .27, cy - r * .25]); }
    return true;
  }
  if (mkind === 'haul' && /coil/.test(v)) {
    // the end hose drawn in hand over hand and laid in loops on the deck
    document.body.classList.toggle('haul2', !simpleA && hlast !== -1);
    let pullNow = 0; for (const hp of Object.values(hptr)) if (!hp.done && hp.cur) pullNow = Math.max(pullNow, Math.min(r * .5, hp.cur - hp.y));
    coilShow += (pg - coilShow) * .1;
    const lx = cx - r * .1, deckY = cy + r * .62;
    mg.fillStyle = '#7d8088'; mg.fillRect(cx - r * .8, deckY, r * 1.6, r * .05);
    // the hose: down from the boom's tip, through your hands, round to the coil
    mg.lineCap = 'round';
    for (const [c, lw] of [['#9a978f', .12], ['#2b2e36', .08]]) { mg.strokeStyle = c; mg.lineWidth = r * lw;
      mg.beginPath(); mg.moveTo(lx, cy - r * .9); mg.lineTo(lx, cy + r * .35); mg.quadraticCurveTo(lx, deckY - r * .05, lx + r * .3, deckY - r * .06); mg.stroke(); }
    mg.strokeStyle = '#5d606b'; mg.lineWidth = r * .02;
    for (let i = 0; i < 5; i++) { const y = cy - r * .9 + ((i * r * .28 + rope * r * .25 + pullNow) % (r * 1.25)); mg.beginPath(); mg.moveTo(lx - r * .045, y); mg.lineTo(lx + r * .045, y); mg.stroke(); }
    const loops = Math.round(coilShow * 5);
    for (let i = 0; i < Math.max(1, loops); i++) for (const [c, lw] of [['#9a978f', .085], ['#2b2e36', .05]]) { mg.strokeStyle = c; mg.lineWidth = r * lw; mg.beginPath(); mg.ellipse(cx + r * .45, deckY - r * .06 - i * r * .05, r * .22, r * .07, 0, 0, Math.PI * 2); mg.stroke(); }
    gloves(lx, cx, cy, r);
    return true;
  }
  if (mkind === 'stab' && /hose/.test(v)) {
    // the end hose lying on the deck, kicking as the air comes: flick it up and into the barrow,
    // so the slurry that comes first goes to waste, not onto the deck
    const deckY = cy + r * .45, up = stabbed ? 1 : (mdown ? Math.max(0, Math.min(.6, -fy / (r * .6))) : 0), kick = stabbed ? 0 : Math.sin(tn / 70) * r * .02;
    mg.fillStyle = '#7d8088'; mg.fillRect(cx - r * .8, deckY, r * 1.6, r * .05);
    // (the waste barrow, on the right)
    const wx = cx + r * .42, wy = deckY - r * .28;
    mg.fillStyle = '#2f6fd0'; mg.beginPath(); mg.moveTo(wx - r * .22, wy); mg.lineTo(wx + r * .22, wy); mg.lineTo(wx + r * .14, wy + r * .2); mg.lineTo(wx - r * .14, wy + r * .2); mg.closePath(); mg.fill();
    mg.fillStyle = '#2b2e36'; mg.beginPath(); mg.arc(wx + r * .16, deckY - r * .02, r * .05, 0, Math.PI * 2); mg.fill();
    const bx = cx - r * .6, by = deckY - r * .05, ex = stabbed ? wx - r * .05 : bx + r * .6 * Math.cos(up * 1.2), ey = stabbed ? wy - r * .2 : by - r * .6 * Math.sin(up * 1.2) + kick;
    mg.lineCap = 'round';
    for (const [c, lw] of [[stabbed ? '#7cd992' : '#9a978f', .15], ['#2b2e36', .11]]) { mg.strokeStyle = c; mg.lineWidth = r * lw;
      mg.beginPath(); mg.moveTo(cx - r * .9, by); mg.lineTo(bx, by); mg.quadraticCurveTo(bx + (ex - bx) * .3, stabbed ? ey - r * .15 : by, ex, ey); mg.stroke(); }
    mg.fillStyle = '#15171d'; mg.beginPath(); mg.arc(ex, ey, r * .05, 0, Math.PI * 2); mg.fill();
    const arrived = !(now && now.prog >= 0 && now.prog < .97);
    if (!stabbed) { const q = now && now.prog >= 0 ? Math.min(1, now.prog) : (tn / 900) % 1, sx = cx - r * .9 + q * (ex - cx + r * .9), sy = q * (ex - (cx - r * .9)) < bx - cx + r * .9 ? by : by + (ey - by) * Math.min(1, (sx - bx) / Math.max(1, ex - bx)); mg.fillStyle = '#c4c0b6'; mg.beginPath(); mg.ellipse(sx, sy, r * .06, r * .045, 0, 0, Math.PI * 2); mg.fill(); }   // (the slurry on its way)
    if (stabbed) { const since = tn - downAt; mg.fillStyle = since < 1200 ? '#c4c0b6' : '#9a9da6'; for (let q = 0; q < 5; q++) { const ph = (tn / 350 + q / 5) % 1; mg.beginPath(); mg.arc(ex + r * .02, ey + r * .05 + ph * r * .2, r * .04, 0, Math.PI * 2); mg.fill(); } }
    else if (arrived) { marrow(cx - r * .1, cy + r * .35, cx - r * .1, cy - r * .3); if (!mdown) ghost([cx - r * .3, cy + r * .3, cx - r * .3, cy - r * .2]); }
    else { mg.strokeStyle = 'rgba(244,242,236,.6)'; mg.lineWidth = r * .03; mg.setLineDash([r * .05, r * .04]); mg.beginPath(); mg.arc(bx, by, r * .12, 0, Math.PI * 2); mg.stroke(); mg.setLineDash([]); }   // (where it'll come out: watch it)
    return true;
  }
  if (mkind === 'pull' && /measur/.test(v)) {
    // the slump: the cone upside down beside the slumped concrete, the rod across its top, and the
    // tape run down from the rod to the concrete's top. Drag down to run it; let go and it stays put
    // (live from the game when it sends the tape: mm run so far, mm to the slumped top)
    const live = now && typeof now.mm === 'number', mmTo = live ? now.mm_to : 80, pxmm = r * .0034;
    const bY = cy + r * .55, tY = cy - r * .35, sl = Math.min(r * .8, mmTo * pxmm);
    mg.fillStyle = '#5d606b'; mg.fillRect(cx - r * .7, bY, r * 1.4, r * .06);
    mg.strokeStyle = '#c4c0b6'; mg.lineWidth = r * .035;
    const kx = cx + r * .38; mg.beginPath(); mg.moveTo(kx - r * .1, bY); mg.lineTo(kx - r * .2, tY); mg.lineTo(kx + r * .2, tY); mg.lineTo(kx + r * .1, bY); mg.stroke();
    mg.fillStyle = '#9a9da6'; mg.beginPath(); mg.moveTo(cx - r * .55, bY); mg.quadraticCurveTo(cx - r * .38, tY + sl, cx - r * .18, tY + sl); mg.quadraticCurveTo(cx - r * .02, tY + sl, cx + r * .1, bY); mg.closePath(); mg.fill();
    mg.strokeStyle = '#f4f2ec'; mg.lineWidth = r * .04; mg.lineCap = 'round'; mg.beginPath(); mg.moveTo(kx + r * .3, tY - r * .02); mg.lineTo(cx - r * .4, tY - r * .02); mg.stroke();
    const run = live ? Math.min(sl, now.mm * pxmm) : (pg >= 1 ? sl : (mdown ? Math.max(0, Math.min(sl, fy * .7)) : 0)), at = run >= sl - r * .01, tx = cx - r * .18;
    if (live) lastMM = now.mm;
    mg.fillStyle = at ? '#ffd23f' : '#ffd23f99'; mg.fillRect(tx - r * .035, tY, r * .07, run);
    mg.fillStyle = '#15171d'; for (let y = tY + r * .05; y < tY + run; y += r * .05) mg.fillRect(tx - r * .035, y, r * .03, r * .008);
    mg.fillStyle = '#c4c0b6'; mg.fillRect(tx - r * .07, tY - r * .1, r * .14, r * .08);
    if (at) { mg.strokeStyle = '#ffd23f'; mg.lineWidth = r * .02; mg.beginPath(); mg.arc(tx, tY + sl, r * .08, 0, Math.PI * 2); mg.stroke(); }
    // (the reading, live, above the rod: what you'd read off it, to the nearest 5 mm)
    if (live && (mdown || now.mm > 0)) word((Math.round(now.mm / 5) * 5) + ' mm', at, tx - r * .3, tY - r * .22);
    if (!at && !(pg >= 1)) { marrow(tx + r * .14, tY + r * .02, tx + r * .14, tY + sl); if (!mdown) ghost([tx, cy - r * .3, tx, cy + r * .15]); }
    return true;
  }
  if ((mkind === 'pull' && /outrigger/.test(v))) {
    // the boom truck from behind: hold the valve lever over and the outrigger runs out, then
    // its jack comes down onto the timber pad
    const on = holdOn(), k = Math.max(pg, 0), out = Math.min(1, k / .6), down = Math.max(0, (k - .6) / .4);
    const gY = cy + r * .5, bx = cx + r * .05;
    mg.fillStyle = '#7d8088'; mg.fillRect(cx - r * .9, gY, r * 1.8, r * .05);
    mg.fillStyle = '#c9a96b'; mg.fillRect(bx + r * .5, gY - r * .05, r * .2, r * .05);
    mg.fillStyle = '#f4f2ec'; mg.fillRect(bx - r * .28, gY - r * .62, r * .56, r * .42);
    mg.fillStyle = '#2b2e36'; mg.fillRect(bx - r * .26, gY - r * .2, r * .12, r * .2); mg.fillRect(bx + r * .14, gY - r * .2, r * .12, r * .2);
    const ex = bx + r * .26 + out * r * .34, ly = gY - r * .3;
    mg.fillStyle = '#ffc72c'; mg.fillRect(bx + r * .2, ly - r * .04, ex - bx - r * .2, r * .08);
    mg.fillStyle = '#9a978f'; mg.fillRect(ex - r * .05, ly, r * .1, r * .05 + down * (gY - ly - r * .1));
    mg.fillStyle = '#5d606b'; mg.fillRect(ex - r * .08, ly + r * .05 + down * (gY - ly - r * .1), r * .16, r * .04);
    const pull = mdown ? Math.max(-.2, Math.min(1, fy / (r * .4))) : 0;
    lever(cx - r * .58, cy + r * .3, r, -.3 + pull * .9, on);
    if (k < .97) { marrow(cx - r * .38, cy - r * .3, cx - r * .38, cy + r * .4); if (!mdown) ghost([cx - r * .58, cy - r * .2, cx - r * .58, cy + r * .25]); }
    return true;
  }
  if ((mkind === 'pull' || mkind === 'push') && /boom/.test(v)) {
    // the boom truck side on: hold the lever over and the boom folds up into an A off its rest,
    // or folds back down onto it
    const on = holdOn(), aUp = mkind === 'push', k = aUp ? pg : 1 - pg;
    const gY = cy + r * .45, tx = cx - r * .1;
    mg.fillStyle = '#7d8088'; mg.fillRect(cx - r * .9, gY, r * 1.8, r * .05);
    mg.fillStyle = '#2b2e36'; for (const wx of [-.45, -.25, .3]) { mg.beginPath(); mg.arc(tx + r * wx, gY - r * .06, r * .07, 0, Math.PI * 2); mg.fill(); }
    mg.fillStyle = '#f4f2ec'; mg.fillRect(tx - r * .6, gY - r * .2, r * .95, r * .1); mg.fillRect(tx + r * .2, gY - r * .38, r * .2, r * .2);
    // (two sections on the turret: the first lifts, the second hangs back off its tip in an A)
    const px = tx - r * .45, py = gY - r * .24, L = r * .55, a1 = -k * Math.PI / 3, b2 = Math.PI * (1 - k) + k * Math.PI / 3;
    const jx = px + Math.cos(a1) * L, jy = py + Math.sin(a1) * L;
    mg.strokeStyle = on ? '#ffd23f' : '#ffc72c'; mg.lineWidth = r * .07; mg.lineCap = 'round';
    mg.beginPath(); mg.moveTo(px, py); mg.lineTo(jx, jy); mg.lineTo(jx + Math.cos(b2) * L * .85, jy + Math.sin(b2) * L * .85); mg.stroke();
    mg.fillStyle = '#5d606b'; mg.beginPath(); mg.arc(px, py, r * .05, 0, Math.PI * 2); mg.fill();
    mg.fillStyle = '#c4c0b6'; mg.fillRect(tx + r * .05, gY - r * .26, r * .1, r * .06);
    const lv = mdown ? Math.max(-1, Math.min(1, -fy / (r * .4))) : 0;
    lever(cx + r * .62, cy + r * .1, r, -lv * .7, on);
    if (pg < .97) { if (aUp) marrow(cx + r * .35, cy + r * .3, cx + r * .35, cy - r * .35); else marrow(cx + r * .35, cy - r * .35, cx + r * .35, cy + r * .3);
      if (!mdown) ghost(aUp ? [cx + r * .45, cy + r * .25, cx + r * .45, cy - r * .2] : [cx + r * .45, cy - r * .2, cx + r * .45, cy + r * .25]); }
    return true;
  }
  if (mkind === 'shovel' && /scoop/.test(v)) {
    // a failed slump goes back in the barrow: dig the scoop in (down), lift it over and tip it in (up)
    const bY = cy + r * .5, sfy = mdown ? Math.max(-r * .5, Math.min(r * .5, myNow - pr.top - h / 2)) : 0;
    mg.fillStyle = '#5d606b'; mg.fillRect(cx - r * .7, bY, r * .8, r * .06);
    mg.fillStyle = '#9a9da6'; mg.beginPath(); mg.moveTo(cx - r * .62, bY); mg.quadraticCurveTo(cx - r * .3, cy + r * .1, cx + r * .02, bY); mg.closePath(); mg.fill();
    // the barrow on the right, filling with each scoop
    const wx = cx + r * .42, wy = cy + r * .15;
    mg.fillStyle = '#2f6fd0'; mg.beginPath(); mg.moveTo(wx - r * .26, wy); mg.lineTo(wx + r * .26, wy); mg.lineTo(wx + r * .16, wy + r * .22); mg.lineTo(wx - r * .16, wy + r * .22); mg.closePath(); mg.fill();
    mg.fillStyle = '#2b2e36'; mg.beginPath(); mg.arc(wx + r * .2, wy + r * .3, r * .07, 0, Math.PI * 2); mg.fill();
    mg.strokeStyle = '#9a978f'; mg.lineWidth = r * .03; mg.beginPath(); mg.moveTo(wx - r * .2, wy + r * .2); mg.lineTo(wx - r * .3, bY); mg.stroke();
    const sx = cx - r * .3, sy = cy + r * .2 + sfy * .6;
    mg.fillStyle = '#c4c0b6'; mg.beginPath(); mg.moveTo(sx - r * .14, sy); mg.lineTo(sx + r * .1, sy); mg.quadraticCurveTo(sx + r * .12, sy + r * .12, sx - r * .02, sy + r * .12); mg.closePath(); mg.fill();
    mg.strokeStyle = '#c9a96b'; mg.lineWidth = r * .045; mg.lineCap = 'round'; mg.beginPath(); mg.moveTo(sx - r * .14, sy); mg.lineTo(sx - r * .32, sy - r * .1); mg.stroke();
    if (dug) { mg.fillStyle = '#9a9da6'; mg.beginPath(); mg.arc(sx - r * .02, sy + r * .02, r * .07, 0, Math.PI * 2); mg.fill(); }
    const ft = (tn - tossAt) / 420;
    if (ft >= 0 && ft < 1) { const qx = sx + (wx - sx) * ft, qy = (sy + (wy - sy) * ft) - Math.sin(ft * Math.PI) * r * .3; mg.fillStyle = '#9a9da6'; mg.beginPath(); mg.arc(qx, qy, r * .07, 0, Math.PI * 2); mg.fill(); }
    if (!dug) marrow(cx + r * .68, cy - r * .5, cx + r * .68, cy + r * .1); else marrow(cx + r * .68, cy + r * .1, cx + r * .68, cy - r * .5);
    if (!mdown) ghost([cx - r * .1, cy - r * .3, cx - r * .1, cy + r * .35], true);
    return true;
  }
  return false;
}
function drawMove() {
  requestAnimationFrame(drawMove);
  if (!document.body.classList.contains('mv')) return;
  const w = mcv.clientWidth, h = mcv.clientHeight;
  if (mcv.width !== Math.round(w * dpr)) { mcv.width = Math.round(w * dpr); mcv.height = Math.round(h * dpr); }
  mg.setTransform(dpr, 0, 0, dpr, 0, 0);
  mg.clearRect(0, 0, w, h);
  const cx = w / 2, cy = h / 2, r = w / 2;
  if (mkind || performance.now() - doneAt < 700) showLabel();
  // (no input: after 4 s untouched the rim pulses and a soft nudge sounds, every 4 s)
  const idle = !mdown && !Object.keys(hptr).length && !Object.keys(tptr).length ? (performance.now() - idleSince) / 1000 : 0;
  bigGhost = idle > 8 || misses >= 2;
  if (idle > 4 && idle < 30) {
    const ph = (idle - 4) % 2;
    if (ph < 1) { mg.strokeStyle = 'rgba(244,242,236,' + (.8 * (1 - ph)).toFixed(2) + ')'; mg.lineWidth = r * .035; mg.setLineDash([r * .05, r * .05]); mg.beginPath(); mg.arc(cx, cy, r * (.9 + ph * .08), 0, Math.PI * 2); mg.stroke(); mg.setLineDash([]); }
    if (idle > 8 && idleSnd < 1) { idleSnd++; snd('nudge'); buzz(BUZZ.press); send('ml nudge'); }
    if (idle > 15 && idleSnd < 2) { idleSnd++; snd('nudge'); mswap.classList.add('offer'); }
  }
  if (misses >= 3) mswap.classList.add('offer');
  // the player's own stroke when it went wrong: a red streak that fades
  const rt = (performance.now() - redAt) / 700;
  if (rt < 1 && redTrail.length > 1) {
    const path = () => { mg.beginPath(); redTrail.forEach(([x, y], i) => i ? mg.lineTo(x, y) : mg.moveTo(x, y)); };
    mg.globalAlpha = 1 - rt; mg.lineCap = 'round'; mg.lineJoin = 'round';
    mg.strokeStyle = '#ff5a5f'; mg.lineWidth = r * .11; path(); mg.stroke();
    mg.strokeStyle = '#fff'; mg.lineWidth = r * .045; mg.setLineDash([r * .07, r * .06]); path(); mg.stroke(); mg.setLineDash([]);
    const [ex, ey] = redTrail[redTrail.length - 1], xs = r * .09;
    mg.strokeStyle = '#15171d'; mg.lineWidth = r * .08; mg.beginPath(); mg.moveTo(ex - xs, ey - xs); mg.lineTo(ex + xs, ey + xs); mg.moveTo(ex + xs, ey - xs); mg.lineTo(ex - xs, ey + xs); mg.stroke();
    mg.strokeStyle = '#fff'; mg.lineWidth = r * .04; mg.beginPath(); mg.moveTo(ex - xs, ey - xs); mg.lineTo(ex + xs, ey + xs); mg.moveTo(ex + xs, ey - xs); mg.lineTo(ex - xs, ey + xs); mg.stroke();
    mg.globalAlpha = 1;
  }
  if ((mkind === 'sweep' || mkind === 'wave') && mdown && !holdOn() && !(now && now.gold) && performance.now() - downAt > 600) fault('KEEP IT MOVING');
  if (performance.now() - faultAt > 200) faultOn = false;
  const sk = performance.now() - shakeAt;
  if (sk < 130) { const a = shakeAmp * (1 - sk / 130); mpad.style.transform = 'translate(' + ((Math.random() - .5) * 2 * a).toFixed(1) + 'px,' + ((Math.random() - .5) * 2 * a).toFixed(1) + 'px)'; shook = true; }
  else if (shook) { mpad.style.transform = ''; shook = false; }
  if (CRANE[mkind]) drawCrane(cx, cy, r);
  else if (drawJob(cx, cy, r, w, h)) { /* (a pump, hose, truck bay, slump or boom truck job: drawJob) */ }
  else if (mkind === 'strike') {
    // a pin end and the hammer over it; the ring closes on the pin, NOW! once it's there
    const k = Math.min(1, (performance.now() - lastHit) / RING_MS), ready = k >= 1;
    if (ready && !flashGood && performance.now() - flashAt < 1000) flashAt = -1e9;
    // (a wedge clamp's own steps get the clamp: each half hammered down looking down the pipe,
    // then side on for the wedge; anything else is a pin end)
    const sv = vb(), pg = now && typeof now.prog === 'number' && now.prog > 0 ? Math.min(1, now.prog) : 0;
    let tx = cx, ty = cy + r * .1, tr = r * .34, flip = false, hs = 1;
    // (from the halves to the wedge the camera swings a quarter round the clamp, a 3D turn: it
    // starts looking down the pipe, rises a little as it goes round, and ends side on)
    const view = /half down tight/.test(sv) ? 'end' : (/wedge home/.test(sv) ? 'side' : 'pin');
    if (view !== clampView) { if (clampView === 'end' && view === 'side') povAt = performance.now(); clampView = view; }
    const turn = view === 'side' ? (performance.now() - povAt) / TURN_MS : 1;
    if (turn < 1) {
      clampTurn(cx, cy, r, turn);
    } else if (/half down tight/.test(sv)) {
      const first = !/other half/.test(sv), sl = Math.min(1, pg * 2), sr = Math.max(0, pg * 2 - 1);
      clampEnd(cx, cy + r * .14, r, 0, [first ? '#ffd23f' : '#7cd992', first ? '#c4c0b6' : '#ffd23f'], [1 - sl, 1 - sr], -2 * r * .42 + r * .03);
      // (hit the lit half on its outside)
      tx = cx + (first ? -1 : 1) * r * .5; ty = cy + r * .14; tr = r * .14; flip = first; hs = .7;   // (the hammer comes in from outside that half)
    } else if (/wedge home/.test(sv)) {
      const [wx, wt] = clampSide(cx, cy + r * .1, r * .85, pg);
      tx = wx; ty = wt; tr = r * .12; hs = .7; flip = false;   // (the hammer comes down on the wedge's head from above)
    } else if (/^(tap|knock)/.test(sv)) {
      // a blocked line: tap along the pipe and listen; a full pipe thuds where the hollow one rings
      const hh = performance.now() - heardAt, full = hh < 2500 && heardWord !== 'ring';
      mg.fillStyle = '#9a978f'; mg.fillRect(cx - r * .85, cy + r * .02, r * 1.7, r * .26);
      mg.fillStyle = '#c4c0b6'; mg.fillRect(cx - r * .85, cy + r * .02, r * 1.7, r * .05);
      if (full) { mg.globalAlpha = Math.min(1, 1.5 - hh / 2500); mg.fillStyle = '#6f727a'; mg.fillRect(cx - r * .3, cy + r * .08, r * .6, r * .16); mg.globalAlpha = 1;   // (the pipe's packed: concrete in it)
        // (a thud: one short flat bar, not rings)
        mg.strokeStyle = heardWord === 'found' ? '#ffd23f' : '#f4f2ec'; mg.lineWidth = r * .06; mg.lineCap = 'round';
        if (hh < 700) { const k = hh / 700; mg.globalAlpha = 1 - k; mg.beginPath(); mg.moveTo(cx - r * (.15 + k * .1), cy - r * .2); mg.lineTo(cx + r * (.15 + k * .1), cy - r * .2); mg.stroke(); mg.globalAlpha = 1; } }
      mg.fillStyle = '#5d606b'; mg.fillRect(cx - r * .48, cy - r * .02, r * .12, r * .34); mg.fillRect(cx + r * .4, cy - r * .02, r * .12, r * .34);   // (the joints' clamps)
      const since = performance.now() - lastHit;
      if (since < 600 && !(performance.now() - heardAt < 600 && heardWord !== 'ring')) { mg.strokeStyle = 'rgba(244,242,236,' + (1 - since / 600).toFixed(2) + ')'; mg.lineWidth = r * .025;
        for (let i = 1; i <= 3; i++) { mg.beginPath(); mg.arc(cx, cy + r * .15, r * (.18 + i * .1 + since / 3000), -Math.PI * .85, -Math.PI * .15); mg.stroke(); } }
      tx = cx; ty = cy + r * .02; tr = r * .12; hs = .7;
    } else {
      mg.fillStyle = '#5d606b'; mg.beginPath(); mg.arc(cx, cy + r * .1, r * .26, 0, Math.PI * 2); mg.fill();
      mg.fillStyle = '#9a978f'; mg.beginPath(); mg.arc(cx, cy + r * .1, r * .14, 0, Math.PI * 2); mg.fill();
    }
    if (turn < 1) { /* (no ring or hammer while the view turns) */ } else {
    mg.lineWidth = r * (ready ? .1 : .05); mg.strokeStyle = ready ? '#ffd23f' : '#f4f2ec';
    if (!ready) mg.setLineDash([r * .08, r * .06]);
    mg.beginPath(); mg.arc(tx, ty, tr + r * .5 * (1 - k), 0, Math.PI * 2); mg.stroke(); mg.setLineDash([]);
    // the hammer: it whips down onto the pin on a tap (90 ms), then winds back up as the ring closes
    const since = performance.now() - lastHit, lift = since < 90 ? 1 - since / 90 : Math.min(1, (since - 90) / (RING_MS - 90));
    mg.save(); mg.translate(tx + (flip ? -1 : 1) * r * .55 * hs, ty); mg.scale(flip ? -hs : hs, hs); mg.rotate(hs < 1 ? .05 + lift * 1.2 : -.5 - lift * .9);   // (on a clamp the hammer's raised over its target)
    mg.strokeStyle = '#c9a96b'; mg.lineWidth = r * .07; mg.lineCap = 'round';
    mg.beginPath(); mg.moveTo(0, 0); mg.lineTo(-r * .5, 0); mg.stroke();
    mg.fillStyle = '#f4f2ec'; mg.fillRect(-r * .62, -r * .12, r * .16, r * .24); mg.restore();
    if (!mdown && ready) ghost([tx, ty, tx, ty], true);
    }
  } else if (mkind === 'twist') {
    // a bolt end-on with its nut (or the shackle pin), turning with your thumb, and the way to go
    const shackle = now && /shackle/i.test(now.verb || '');
    if (shackle) {
      // the bow (a U, end on) holds still; the pin through its eyes turns with your thumb
      mg.strokeStyle = '#9a978f'; mg.lineWidth = r * .1; mg.lineCap = 'round';
      mg.beginPath(); mg.moveTo(cx - r * .3, cy); mg.lineTo(cx - r * .3, cy + r * .18); mg.arc(cx, cy + r * .18, r * .3, Math.PI, 0, true); mg.lineTo(cx + r * .3, cy); mg.stroke();
    }
    mg.save(); mg.translate(cx, cy); mg.rotate(nutAng);
    {
      mg.fillStyle = '#9a978f'; mg.beginPath();
      for (let i = 0; i < 6; i++) { const a = Math.PI / 3 * i; mg.lineTo(Math.cos(a) * r * .32, Math.sin(a) * r * .32); }
      mg.closePath(); mg.fill();
      mg.strokeStyle = '#15171d'; mg.lineWidth = r * .03; mg.beginPath(); mg.moveTo(r * .1, 0); mg.lineTo(r * .3, 0); mg.stroke();
      mg.fillStyle = '#5d606b'; mg.beginPath(); mg.arc(0, 0, r * .12, 0, Math.PI * 2); mg.fill();
    }
    mg.restore();
    // the turn arrow, most of the way round, in the way to turn
    mg.strokeStyle = 'rgba(255,210,63,.9)'; mg.fillStyle = mg.strokeStyle; mg.lineWidth = r * .08; mg.lineCap = 'round';
    const a0 = -Math.PI * .85, a1 = Math.PI * .45;
    mg.beginPath(); mg.arc(cx, cy, r * .62, a0, a1, false); mg.stroke();
    const ae = mdir > 0 ? a1 : a0, tx = cx + Math.cos(ae) * r * .62, ty = cy + Math.sin(ae) * r * .62, dA = ae + mdir * Math.PI / 2;
    mg.beginPath(); mg.moveTo(tx + Math.cos(dA) * r * .16, ty + Math.sin(dA) * r * .16);
    mg.lineTo(tx + Math.cos(dA + 2.3) * r * .13, ty + Math.sin(dA + 2.3) * r * .13); mg.lineTo(tx + Math.cos(dA - 2.3) * r * .13, ty + Math.sin(dA - 2.3) * r * .13); mg.closePath(); mg.fill();
    if (!mdown) { const t = (performance.now() / 1400) % 1, a = (mdir > 0 ? a0 : a1) + mdir * t * (a1 - a0) * (mdir > 0 ? 1 : -1); ghost([cx + Math.cos(a) * r * .62, cy + Math.sin(a) * r * .62, cx + Math.cos(a) * r * .62, cy + Math.sin(a) * r * .62], true); }
  } else if (mkind === 'steady') {
    // the poker: a rod in the concrete; bubbles while it works; ease it up slowly after
    const on = holdOn(), dip = on ? r * .22 : 0;
    mg.fillStyle = '#7d8088'; mg.fillRect(cx - r * .62, cy + r * .15, r * 1.24, r * .5);
    mg.fillStyle = '#5d606b'; for (let i = 0; i < 9; i++) mg.fillRect(cx - r * .6 + i * r * .14, cy + r * .15, r * .07, r * .03);
    mg.strokeStyle = on ? '#ffd23f' : '#f4f2ec'; mg.lineWidth = r * .1; mg.lineCap = 'round';
    mg.beginPath(); mg.moveTo(cx, cy - r * .55 + dip); mg.lineTo(cx, cy + r * .1 + dip); mg.stroke();
    mg.lineWidth = r * .035; mg.beginPath(); mg.moveTo(cx, cy - r * .55 + dip); mg.quadraticCurveTo(cx + r * .3, cy - r * .7, cx + r * .5, cy - r * .5); mg.stroke();
    if (on) { mg.fillStyle = '#f4f2ec'; for (let i = 0; i < 7; i++) { const ph = ((performance.now() / 650) + i / 7) % 1; mg.globalAlpha = 1 - ph; mg.beginPath(); mg.arc(cx + Math.sin(i * 2.1) * r * .45, cy + r * .6 - ph * r * .5, r * .04 + ph * r * .02, 0, Math.PI * 2); mg.fill(); } mg.globalAlpha = 1; }
    const settled = now && now.prog >= .85;
    // (once the bubbles stop, the only way is up: lifting it out is right, not a wobble)
    if (settled) marrow(cx + r * .45, cy + r * .1, cx + r * .45, cy - r * .4);
    else if (!on) marrow(cx + r * .45, cy - r * .35, cx + r * .45, cy + r * .1);
    if (!mdown && !settled) ghost([cx - r * .3, cy - r * .1, cx - r * .3, cy - r * .1], true);
  } else if (mkind === 'pull' || mkind === 'sweep') {
    // on the wet slab: the screed board (or broom) dragged back towards you, or the bull
    // float's blade worked out and back on its long handle
    const pr = mpad.getBoundingClientRect(), on = holdOn();
    const fy = mdown ? Math.max(-r * .55, Math.min(r * .55, myNow - pr.top - h / 2)) : (mkind === 'pull' ? -r * .35 : 0);
    mg.save(); mg.beginPath(); mg.arc(cx, cy, r * .78, 0, Math.PI * 2); mg.clip();
    mg.fillStyle = '#6f727a'; mg.fillRect(cx - r, cy - r, r * 2, r * 2);
    // the finished strip behind the tool (smooth), wet ahead of it
    mg.fillStyle = 'rgba(244,242,236,.14)'; mg.fillRect(cx - r, cy - r, r * 2, Math.max(0, fy + r));
    mg.restore();
    const ink = on ? '#ffd23f' : '#f4f2ec', y = cy + fy;
    mg.strokeStyle = ink; mg.lineCap = 'round';
    if (mkind === 'pull') {
      const broom = now && /broom/i.test(now.verb || ''), t = performance.now() / 1300 % 1;
      const sx = broom ? 0 : (mdown ? Math.max(-r * .2, Math.min(r * .2, mxNow - cx0)) : Math.sin(t * Math.PI * 8) * r * .12);
      mg.lineWidth = r * (broom ? .08 : .12); mg.beginPath(); mg.moveTo(cx - r * .55 + sx, y); mg.lineTo(cx + r * .55 + sx, y); mg.stroke();
      if (broom) { mg.lineWidth = r * .02; for (let i = -10; i <= 10; i++) { mg.beginPath(); mg.moveTo(cx + i * r * .05, y); mg.lineTo(cx + i * r * .05, y - r * .1); mg.stroke(); } }
      mg.lineWidth = r * .04; mg.beginPath(); mg.moveTo(cx + sx, y); mg.lineTo(cx + sx * .4, y + r * .45); mg.stroke();
      marrow(cx + r * .68, cy - r * .5, cx + r * .68, cy + r * .45);
      if (!broom) { marrow(cx - r * .5, cy + r * .58, cx + r * .3, cy + r * .58, true); if (mdown && !on && myNow - my0 > r * .25) fault('KEEP SAWING'); }
    } else {
      mg.fillStyle = ink; mg.beginPath(); mg.ellipse(cx, y, r * .42, r * .1, 0, 0, Math.PI * 2); mg.fill();
      mg.lineWidth = r * .04; mg.beginPath(); mg.moveTo(cx, y); mg.lineTo(cx, cy + r * .95); mg.stroke();
      marrow(cx + r * .68, cy + r * .45, cx + r * .68, cy - r * .45, true);
    }
    if (!mdown && mkind === 'pull' && !/broom/i.test((now && now.verb) || '')) {
      // (the ghost saws side to side on its way back)
      const t = (performance.now() / 1600) % 1, gx = cx - r * .2 + Math.sin(t * Math.PI * 8) * r * .15, gy = cy - r * .35 + r * .75 * t;
      ghost([gx, gy, gx, gy], true);
    } else if (!mdown) ghost(mkind === 'pull' ? [cx - r * .25, cy - r * .35, cx - r * .25, cy + r * .4] : [cx - r * .25, cy + r * .35, cx - r * .25, cy - r * .35], mkind === 'sweep');

  } else if (mkind === 'clip' && (mdir < 0 || /sling|hook/.test(vb()))) {
    // a sling's hook onto a lifting lug (slide it in, flick the latch shut), or taking
    // a clip or hook off (flick it up off, slide it out to the left)
    if (csnap && performance.now() - snapAt > 950 && mdir > 0) { cthread = 0; csnap = false; }
    // (four legs: a pip for each, a tick in the ones that are on)
    if (hookPips()) pips(4, slingLegs, cx, cy - r * .82, r);
    const hookJob = /sling|hook/.test(vb()), upNow = csnap && /send it up/.test(vb()) ? Math.min(1, (performance.now() - snapAt) / 900) : 0;
    mg.save(); mg.translate(0, -upNow * r * .35);
    if (hookJob && mdir > 0) {
      // a lifting lug (padeye) welded on the section's top: a round-topped plate with its eye
      mg.fillStyle = '#7d8088'; mg.fillRect(cx - r * .45, cy + r * .12, r * .9, r * .12);
      mg.fillStyle = '#9a978f'; mg.beginPath(); mg.moveTo(cx - r * .14, cy + r * .12); mg.lineTo(cx - r * .14, cy - r * .05); mg.arc(cx, cy - r * .05, r * .14, Math.PI, 0); mg.lineTo(cx + r * .14, cy + r * .12); mg.closePath(); mg.fill();
    } else { mg.fillStyle = '#9a978f'; mg.fillRect(cx - r * .12, cy - r * .5, r * .24, r * .62); }
    mg.fillStyle = '#15171d'; mg.beginPath(); mg.arc(cx, cy - r * .05, r * .07, 0, Math.PI * 2); mg.fill();
    if (mdir > 0) {
      const tip = cx - r * .35 + r * .4 * Math.min(1, cthread), shut = csnap;
      mg.strokeStyle = shut ? '#7cd992' : (cthread >= 1 ? '#ffd23f' : '#c4c0b6'); mg.lineWidth = r * .1; mg.lineCap = 'round';
      // the hook: a heavy forged shank from the sling, the bowl through the lug's eye
      mg.beginPath(); mg.moveTo(tip - r * .3, cy - r * .5); mg.lineTo(tip - r * .3, cy - r * .05); mg.arc(tip - r * .15, cy - r * .05, r * .15, Math.PI, 0, true); mg.stroke();
      // the chain sling leg going up to the crane: three links
      if (/send it up/.test(vb())) { const gw = cx - r * .3 + r * .4, gy = cy - r * .78; mg.strokeStyle = '#c9a96b'; mg.lineWidth = r * .045; mg.beginPath(); mg.moveTo(tip - r * .3, cy - r * .5); mg.lineTo(tip - r * .3, gy); mg.stroke();
        mg.strokeStyle = '#9a978f'; mg.lineWidth = r * .03; mg.beginPath(); mg.arc(gw - r * .02, gy, r * .1, 0, Math.PI * 2); mg.stroke(); }   // (the rope up to the gin wheel)
      else { mg.strokeStyle = '#9a978f'; mg.lineWidth = r * .025;
      for (let k = 0; k < 3; k++) { mg.beginPath(); mg.ellipse(tip - r * .3, cy - r * .58 - k * r * .1, k % 2 ? r * .025 : r * .04, r * .06, 0, 0, Math.PI * 2); mg.stroke(); } }
      // the latch: open (up) until flicked shut across the hook's mouth
      mg.strokeStyle = shut ? '#7cd992' : '#f4f2ec'; mg.lineWidth = r * .035;
      mg.beginPath(); mg.moveTo(tip - r * .3, cy - r * .2); mg.lineTo(shut ? tip : tip - r * .22, shut ? cy - r * .05 : cy - r * .45); mg.stroke();
      if (!shut) { if (cthread < 1) marrow(cx - r * .55, cy + r * .5, cx + r * .55, cy + r * .5); else marrow(cx + r * .55, cy - r * .5, cx + r * .55, cy + r * .5); }
      if (!mdown && !shut) ghost(cthread >= 1 ? [cx + r * .3, cy - r * .3, cx + r * .3, cy + r * .4] : [cx - r * .5, cy + r * .25, cx + r * .4, cy + r * .25]);
    } else {
      // coming off: up first, then out to the left
      const out = Math.min(1, cthread), lx = cx + r * .25 - out * r * .7, up = cflip ? r * .22 : 0;
      mg.strokeStyle = csnap ? '#7cd992' : (cflip ? '#ffd23f' : '#f4f2ec'); mg.lineWidth = r * .07; mg.lineCap = 'round';
      if (hookJob) { mg.beginPath(); mg.moveTo(lx - r * .1, cy - r * .55 - up); mg.lineTo(lx - r * .1, cy - r * .05 - up); mg.arc(lx + r * .05, cy - r * .05 - up, r * .15, Math.PI, 0, true); mg.stroke(); }
      else { mg.beginPath(); mg.moveTo(lx - r * .45, cy - r * .05); mg.lineTo(lx, cy - r * .05); mg.stroke(); mg.beginPath(); mg.moveTo(lx - r * .45, cy - r * .05); mg.quadraticCurveTo(lx - r * .45, cy - r * .3 - up, lx - r * .1, cy - r * .3 - up); mg.lineTo(lx, cy - r * .3 - up); mg.stroke(); }
      if (!csnap) { if (!cflip) marrow(cx + r * .55, cy + r * .4, cx + r * .55, cy - r * .5); else marrow(cx + r * .55, cy + r * .5, cx - r * .55, cy + r * .5); }
      if (!mdown && !csnap) ghost(cflip ? [cx + r * .4, cy + r * .25, cx - r * .5, cy + r * .25] : [cx + r * .3, cy + r * .3, cx + r * .3, cy - r * .3]);
    }
    mg.restore();
  } else if (mkind === 'clip') {
    // top-down: the pin (with its hole) and the R-clip. Its straight leg slides in from the
    // left through the hole; once it's through, the loop flicks down round the pin.
    mg.fillStyle = '#9a978f'; mg.fillRect(cx - r * .12, cy - r * .62, r * .24, r * 1.24);
    mg.fillStyle = '#15171d'; mg.beginPath(); mg.arc(cx, cy, r * .07, 0, Math.PI * 2); mg.fill();
    const gold = cthread >= 1 && !csnap, ink = csnap ? '#7cd992' : (gold ? '#ffd23f' : '#f4f2ec');
    const tip = cx - r * .3 + r * .55 * Math.min(1, cthread), back = tip - r * .5;
    mg.strokeStyle = ink; mg.lineWidth = r * .07; mg.lineCap = 'round';
    mg.beginPath(); mg.moveTo(back, cy); mg.lineTo(tip, cy); mg.stroke();
    // (a real R-clip: a round eye at the back, and the outer leg with its hump that rides over the pin)
    const ly = csnap ? cy + r * .26 : cy - r * .26, sg = csnap ? 1 : -1, er = r * .13;
    mg.beginPath(); mg.moveTo(back, cy); mg.arc(back, cy + sg * er, er, sg < 0 ? Math.PI / 2 : -Math.PI / 2, sg < 0 ? Math.PI * 1.5 : Math.PI / 2, sg > 0);
    const hx = back + (tip - back) * .55;
    mg.quadraticCurveTo(back + r * .12, ly, hx - r * .14, ly); mg.quadraticCurveTo(hx, ly + sg * r * .1, hx + r * .14, ly); mg.lineTo(tip - r * .02, ly - sg * r * .04); mg.stroke();
    if (!csnap) { if (cthread < 1) marrow(cx - r * .55, cy + r * .5, cx + r * .55, cy + r * .5); else marrow(cx + r * .55, cy - r * .5, cx + r * .55, cy + r * .5); }
    if (!mdown && !csnap) ghost(cthread >= 1 ? [cx + r * .3, cy - r * .3, cx + r * .3, cy + r * .4] : [cx - r * .5, cy + r * .25, cx + r * .4, cy + r * .25]);
  } else if (mkind === 'haul') {
    // a gin wheel up top; the hauling side of the rope comes down the middle to your hands,
    // the load hangs on the far side and climbs as you haul. The hand that's pulling rides
    // down the rope with your thumb; the other reaches up ready for the next pull.
    const pg = now && now.prog > 0 ? Math.min(1, now.prog) : 0, t = performance.now();
    document.body.classList.toggle('haul2', !simpleA && hlast !== -1);
    let pullNow = 0; for (const hp of Object.values(hptr)) if (!hp.done && hp.cur) pullNow = Math.max(pullNow, Math.min(r * .5, hp.cur - hp.y));
    const ropeY = rope * r * .25 + pullNow;                    // (how much rope has come through)
    haulShow += (pg - haulShow) * .1;
    const wx = cx + r * .12, wy = cy - r * .58, wr = r * .16;
    // the wheel, its spokes turning with the rope
    mg.strokeStyle = '#9a978f'; mg.lineWidth = r * .04; mg.beginPath(); mg.arc(wx, wy, wr, 0, Math.PI * 2); mg.stroke();
    for (let i = 0; i < 3; i++) { const q = ropeY / wr + i * Math.PI / 3; mg.lineWidth = r * .02; mg.beginPath(); mg.moveTo(wx - Math.cos(q) * wr, wy - Math.sin(q) * wr); mg.lineTo(wx + Math.cos(q) * wr, wy + Math.sin(q) * wr); mg.stroke(); }
    // the rope: down to your hands on the left of the wheel, down to the load on the right
    const lx = wx - wr, rx = wx + wr, loadY = cy + r * .55 - haulShow * r * .6;
    mg.strokeStyle = '#c9a96b'; mg.lineCap = 'butt'; mg.lineWidth = r * .07;
    mg.beginPath(); mg.moveTo(lx, wy); mg.lineTo(lx, cy + r * .8); mg.moveTo(rx, wy); mg.lineTo(rx, loadY); mg.stroke();
    mg.beginPath(); mg.arc(wx, wy, wr, Math.PI, 0); mg.stroke();
    mg.strokeStyle = '#8a6d3b'; mg.lineWidth = r * .025;
    for (let i = 0; i < 6; i++) { const y = wy + ((i * r * .25 + ropeY) % (r * 1.5)); if (y < cy + r * .78) { mg.beginPath(); mg.moveTo(lx - r * .035, y); mg.lineTo(lx + r * .035, y + r * .04); mg.stroke(); } }
    // the load: a bundle of pins / a pipe on a sling, swinging a touch as it rises
    const sw = Math.sin(t / 380) * r * .02 * (pullNow > 0 ? 1 : .4);
    mg.fillStyle = '#9a978f'; mg.fillRect(rx - r * .12 + sw, loadY, r * .24, r * .14);
    mg.strokeStyle = '#ff8a8d'; mg.lineWidth = r * .02; mg.beginPath(); mg.moveTo(rx, loadY - r * .01); mg.lineTo(rx - r * .1 + sw, loadY + r * .02); mg.moveTo(rx, loadY - r * .01); mg.lineTo(rx + r * .1 + sw, loadY + r * .02); mg.stroke();
    // two gloves on the rope; the next to pull is lit, outlined and bigger, and its half of the pad lights
    const next = hlast === -1 ? 1 : -1;
    mg.save(); mg.beginPath(); mg.arc(cx, cy, r * .9, 0, Math.PI * 2); mg.clip();
    mg.fillStyle = 'rgba(255,210,63,.1)'; mg.fillRect(next < 0 ? cx - r : cx, cy - r, r, r * 2); mg.restore();
    for (const side of [-1, 1]) {
      const hp = Object.values(hptr).find(h => h.side === side && h.cur);
      const gy = hp && !hp.done ? cy - r * .05 + Math.min(r * .5, hp.cur - hp.y) : (side === next ? cy - r * .1 : cy + r * .3);
      const big = side === next ? 1.3 : 1, gx = lx + side * r * .07;
      mg.fillStyle = side === next ? '#ffd23f' : '#c4c0b6';
      mg.beginPath(); mg.ellipse(gx, gy, r * .075 * big, r * .1 * big, 0, 0, Math.PI * 2); mg.fill();
      if (side === next) { mg.strokeStyle = '#fff'; mg.lineWidth = r * .022; mg.stroke(); }
    }
    marrow(cx + next * r * .55, cy - r * .3, cx + next * r * .55, cy + r * .45);
    if (!Object.keys(hptr).length) ghost([cx + next * r * .38, cy - r * .25, cx + next * r * .38, cy + r * .35]);
  } else if (mkind === 'pump' && /grease/.test(vb())) {
    // the grease gun on the S-tube's nipple: the lever goes up and down with your thumb, a stroke a
    // pump, and the fresh grease bead swells out of the seal as the nipple takes it (pump_checks.gd)
    const pr = mpad.getBoundingClientRect(), fy = mdown ? Math.max(-r * .45, Math.min(r * .45, myNow - pr.top - h / 2)) : 0;
    const pg = now && now.prog > 0 ? Math.min(1, now.prog) : 0, nx = cx + r * .42, ny = cy + r * .05;
    // (the S-tube housing and its seal ring on the right, the nipple sticking out of it)
    mg.fillStyle = '#5d606b'; mg.fillRect(nx + r * .08, ny - r * .4, r * .3, r * .8);
    mg.fillStyle = '#2b2e36'; mg.fillRect(nx + r * .06, ny - r * .42, r * .05, r * .84);
    mg.fillStyle = '#ffd23f'; mg.fillRect(nx - r * .02, ny - r * .04, r * .1, r * .08);
    // (the fresh grease, pushing out round the seal)
    if (pg > 0) { mg.fillStyle = '#e0b43a'; mg.beginPath(); mg.ellipse(nx + r * .09, ny + r * .42, r * .05 + pg * r * .1, r * .03 + pg * r * .05, 0, 0, Math.PI * 2); mg.fill(); }
    // the gun: a red barrel lying left of the nipple, its coupler on the nipple, the lever hinged at the head
    mg.fillStyle = '#d2342c'; mg.fillRect(cx - r * .7, ny - r * .1, r * .9, r * .2);
    mg.fillStyle = '#9aa3ad'; mg.fillRect(cx + r * .2, ny - r * .05, r * .22, r * .1);
    mg.save(); mg.translate(cx + r * .2, ny - r * .1); mg.rotate(-.25 - fy / (r * .45) * .35);
    mg.fillStyle = '#c4c0b6'; mg.fillRect(-r * .75, -r * .04, r * .75, r * .08); mg.restore();
    pips(2, Math.min(2, Math.floor(pg * 2 + .001)), cx - r * .62, cy - r * .5, r * .5);
    marrow(cx - r * .6, cy + r * .5, cx - r * .6, cy - r * .3, true);
    if (!mdown) ghost([cx - r * .3, cy + r * .35, cx - r * .3, cy - r * .35], true);
  } else if (mkind === 'pump' && /rod/.test(vb())) {
    // the slump cone on its plate: the rod goes in and out with your thumb, a stroke a rod;
    // the concrete climbs in three layers as the job goes
    const pr = mpad.getBoundingClientRect(), fy = mdown ? Math.max(-r * .45, Math.min(r * .45, myNow - pr.top - h / 2)) : 0;
    const pg = now && now.prog > 0 ? Math.min(1, now.prog) : 0, tY = cy - r * .35, bY = cy + r * .45;
    mg.fillStyle = '#5d606b'; mg.fillRect(cx - r * .55, bY, r * 1.1, r * .06);
    mg.save(); mg.beginPath(); mg.moveTo(cx - r * .14, tY); mg.lineTo(cx + r * .14, tY); mg.lineTo(cx + r * .3, bY); mg.lineTo(cx - r * .3, bY); mg.closePath(); mg.clip();
    mg.fillStyle = '#9a9da6'; mg.fillRect(cx - r * .4, bY - pg * (bY - tY), r * .8, pg * (bY - tY));
    mg.strokeStyle = '#7d8088'; mg.lineWidth = r * .015; for (let i = 1; i < 3; i++) { const ly = bY - (bY - tY) * i / 3; if (pg * 3 > i) { mg.beginPath(); mg.moveTo(cx - r * .4, ly); mg.lineTo(cx + r * .4, ly); mg.stroke(); } }
    mg.restore();
    mg.strokeStyle = '#c4c0b6'; mg.lineWidth = r * .035; mg.beginPath(); mg.moveTo(cx - r * .14, tY); mg.lineTo(cx + r * .14, tY); mg.lineTo(cx + r * .3, bY); mg.moveTo(cx - r * .14, tY); mg.lineTo(cx - r * .3, bY); mg.stroke();
    // the 16 mm rod
    mg.strokeStyle = '#f4f2ec'; mg.lineWidth = r * .045; mg.lineCap = 'round';
    mg.beginPath(); mg.moveTo(cx + r * .02, tY - r * .3 + fy * .6); mg.lineTo(cx + r * .02, tY + r * .35 + fy * .6); mg.stroke();
    // (three layers, each rodded: a pip for each)
    pips(3, Math.min(3, Math.floor(pg * 3 + .001)), cx - r * .62, cy - r * .15, r * .9);
    marrow(cx + r * .6, cy + r * .45, cx + r * .6, cy - r * .45, true);
    if (!mdown) ghost([cx + r * .3, cy + r * .35, cx + r * .3, cy - r * .35], true);
  } else if (mkind === 'pump') {
    // the jack's pump handle on its ram, where your thumb has it; up then down is one stroke
    const pr = mpad.getBoundingClientRect(), fy = mdown ? Math.max(-r * .6, Math.min(r * .6, myNow - pr.top - h / 2)) : 0;
    // (the ram: its polished rod climbs out of the cylinder and lifts the frame as the job goes)
    const kick = Math.max(0, 1 - (performance.now() - beatAt) / 200) * r * .04;
    jackShow += ((now && now.prog > 0 ? Math.min(1, now.prog) : 0) - jackShow) * .18;
    const lift = jackShow * r * .5 + kick;
    mg.fillStyle = '#c4c0b6'; mg.fillRect(cx - r * .48, cy - r * .1 - lift, r * .14, r * .2 + lift);
    mg.fillStyle = '#9a978f'; mg.fillRect(cx - r * .62, cy - r * .2 - lift, r * .42, r * .1);
    mg.fillStyle = '#5d606b'; mg.fillRect(cx - r * .55, cy + r * .1, r * .28, r * .48);
    mg.strokeStyle = '#f4f2ec'; mg.lineWidth = r * .1; mg.lineCap = 'round';
    mg.beginPath(); mg.moveTo(cx - r * .41, cy + r * .1); mg.lineTo(cx + r * .3, cy + r * .1 + fy * .8); mg.stroke();
    marrow(cx + r * .6, cy + r * .45, cx + r * .6, cy - r * .45, true);
    if (!mdown) ghost([cx + r * .3, cy + r * .35, cx + r * .3, cy - r * .35], true);
  } else if (mkind === 'stab' || mkind === 'lever') {
    // The podger, side on along the pin's line: the frame's two cheek plates and, between
    // them, the new section's tongue, its hole out of line. The podger's tip goes into the
    // near cheek's hole and on into the tongue's, so it sits on an angle. The near hole is
    // the fulcrum: rock the handle and the tip drags the tongue into line (the bar comes
    // flat as it does); lined up, push it home through all three.
    const lv = mkind === 'lever', pg = now && now.prog > 0 ? Math.min(1, now.prog) : 0;
    const below = mdir < 0;                                   // (which side the tongue's hole sits)
    const live = lv && mdown ? Math.max(-.4, Math.min(1, levDraw)) * .35 : 0;
    const toff = lv ? (1 - Math.min(1, pg + live)) * r * .17 * (below ? 1 : -1) : 0;
    // looking down the hole: the near hole (a ring) and the tongue's hole behind it, offset;
    // light shows only where they overlap, and the full disc lights gold once they're in line
    { const ex = cx, ey = cy - r * .55, er = r * .15, eo = toff * .9;
      mg.fillStyle = '#3a3d47'; mg.beginPath(); mg.arc(ex, ey, er * 1.5, 0, Math.PI * 2); mg.fill();
      mg.save(); mg.beginPath(); mg.arc(ex, ey, er, 0, Math.PI * 2); mg.clip();
      mg.fillStyle = Math.abs(eo) < r * .01 ? '#ffd23f' : '#fff4c2'; mg.beginPath(); mg.arc(ex, ey + eo, er, 0, Math.PI * 2); mg.fill(); mg.restore();
      mg.strokeStyle = '#f4f2ec'; mg.lineWidth = r * .02; mg.beginPath(); mg.arc(ex, ey, er, 0, Math.PI * 2); mg.stroke();
      mg.strokeStyle = '#c9a96b'; mg.setLineDash([r * .03, r * .02]); mg.beginPath(); mg.arc(ex, ey + eo, er, 0, Math.PI * 2); mg.stroke(); mg.setLineDash([]); }
    mg.save(); mg.translate(cx, cy + r * .2); mg.scale(.72, .72); mg.translate(-cx, -cy);
    const fx = cx - r * .08, fy = cy;                         // the near cheek's hole: the fulcrum
    const slab = (x0, w, y, ink) => { mg.fillStyle = ink; mg.fillRect(x0, cy - r * .42 + y, w, r * .84); mg.fillStyle = '#15171d'; mg.fillRect(x0 - 1, fy + y - r * .065, w + 2, r * .13); };
    slab(cx - r * .62, r * .16, 0, '#7d8088');                // far cheek (frame)
    slab(cx - r * .42, r * .2, toff, '#c9a96b');              // tongue (new section)
    slab(cx - r * .18, r * .16, 0, '#7d8088');                // near cheek (frame)
    // (the tongue's colour isn't the only mark: it carries a hatch)
    mg.save(); mg.beginPath(); mg.rect(cx - r * .42, cy - r * .42 + toff, r * .2, r * .84); mg.clip();
    mg.strokeStyle = 'rgba(21,23,29,.35)'; mg.lineWidth = r * .02; for (let i = -8; i < 8; i++) { mg.beginPath(); mg.moveTo(cx - r * .42 + i * r * .08, cy - r * .5); mg.lineTo(cx - r * .1 + i * r * .08, cy + r * .5); mg.stroke(); }
    mg.restore();
    const home = stabbed ? r * .3 : (lv ? pg * r * .12 : r * .12);
    // the tip sits in the tongue's hole; the bar runs back through the fulcrum to the handle
    const tx = cx - r * .32 - home, ty = fy + toff * .9;
    const ang = Math.atan2(fy - ty, fx - tx), hx = fx + Math.cos(ang) * r * .62, hy = fy + Math.sin(ang) * r * .62;
    mg.strokeStyle = '#f4f2ec'; mg.lineCap = 'round';
    mg.lineWidth = r * .1; mg.beginPath(); mg.moveTo(fx - Math.cos(ang) * r * .05, fy - Math.sin(ang) * r * .05); mg.lineTo(hx, hy); mg.stroke();
    mg.lineWidth = r * .045; mg.beginPath(); mg.moveTo(tx, ty); mg.lineTo(fx, fy); mg.stroke();
    mg.restore();
    if (lv) {
      // push the handle the way that brings the tip, and the tongue, back into line
      const dn = below ? 1 : -1;                              // (tongue low: push the handle down, the tip comes up)
      const ax = cx + r * .66;
      marrow(ax, cy - dn * r * .38, ax, cy + dn * r * .38);
      if (!mdown) ghost([hx, hy, hx, hy + dn * r * .3]);
    } else if (!stabbed) {
      marrow(cx + r * .6, cy + r * .5, cx - r * .05, cy + r * .5);
      if (!mdown) ghost([cx + r * .5, fy, cx + r * .05, fy]);
    }
  } else if (mkind === 'lift' && /rock/.test(vb())) {
    // the hopper's grate from the side with a lump of old concrete on it: both hands lift it up and
    // off, steady (pump_checks.gd: the pump's stopped first)
    const on = holdOn(), pg = liftPg(), gy = cy + r * .35;
    pushShow += (pg - pushShow) * .15;
    mg.fillStyle = '#5d606b'; mg.fillRect(cx - r * .7, gy, r * 1.4, r * .05);
    mg.strokeStyle = '#2b2e36'; mg.lineWidth = r * .02; for (let i = -6; i <= 6; i++) { mg.beginPath(); mg.moveTo(cx + i * r * .11, gy); mg.lineTo(cx + i * r * .11, gy + r * .05); mg.stroke(); }
    // (the concrete backed up under the grate)
    mg.fillStyle = '#6c6f73'; mg.fillRect(cx - r * .7, gy + r * .06, r * 1.4, r * .25);
    const ry = gy - r * .16 - pushShow * r * .6 - (mdown && on ? r * .03 : 0), rx = cx + pushShow * r * .25;
    mg.fillStyle = on ? '#b3afa6' : '#8d8a83'; mg.beginPath(); mg.ellipse(rx, ry, r * .24, r * .16, .2, 0, Math.PI * 2); mg.fill();
    mg.strokeStyle = '#15171d'; mg.lineWidth = r * .015; mg.stroke();
    marrow(cx + r * .62, cy + r * .45, cx + r * .62, cy - r * .45, true);
    if (!mdown) ghost([cx + r * .3, cy + r * .35, cx + r * .3, cy - r * .35], true);
  } else if (mkind === 'lift') {
    // the slump cone lifted straight up, slow and steady; the concrete slumps under it.
    // A gold band on the right rises at the lift's own pace: keep your thumb in it
    const on = holdOn(), pg = liftPg(), bY = cy + r * .45;
    pushShow += (pg - pushShow) * .15;
    const lift = pushShow * r * .55 + (mdown && on ? r * .03 : 0), tY = cy - r * .3;
    mg.fillStyle = '#5d606b'; mg.fillRect(cx - r * .55, bY, r * 1.1, r * .06);
    // the concrete: a cone shape that settles lower and wider as the cone comes off
    const sl = pushShow * r * .3;
    mg.fillStyle = '#9a9da6'; mg.beginPath(); mg.moveTo(cx - r * (.3 + pushShow * .1), bY); mg.quadraticCurveTo(cx - r * .2, tY + sl, cx, tY + sl); mg.quadraticCurveTo(cx + r * .2, tY + sl, cx + r * (.3 + pushShow * .1), bY); mg.closePath(); mg.fill();
    mg.strokeStyle = on ? '#ffd23f' : '#c4c0b6'; mg.lineWidth = r * .035;
    mg.beginPath(); mg.moveTo(cx - r * .14, tY - lift); mg.lineTo(cx + r * .14, tY - lift); mg.lineTo(cx + r * .3, bY - lift); mg.moveTo(cx - r * .14, tY - lift); mg.lineTo(cx - r * .3, bY - lift); mg.stroke();
    // the slump: once it's off, the drop from the cone's height (dashed) to the top of the concrete
    if (pushShow > .5) { const a = Math.min(1, (pushShow - .5) * 2), mx = cx + r * .36;
      mg.globalAlpha = a; mg.strokeStyle = '#f4f2ec'; mg.lineWidth = r * .018; mg.setLineDash([r * .04, r * .03]);
      mg.beginPath(); mg.moveTo(cx - r * .1, tY); mg.lineTo(mx + r * .05, tY); mg.stroke(); mg.setLineDash([]);
      mg.beginPath(); mg.moveTo(mx, tY); mg.lineTo(mx, tY + sl); mg.moveTo(mx - r * .03, tY + r * .03); mg.lineTo(mx, tY); mg.lineTo(mx + r * .03, tY + r * .03);
      mg.moveTo(mx - r * .03, tY + sl - r * .03); mg.lineTo(mx, tY + sl); mg.lineTo(mx + r * .03, tY + sl - r * .03); mg.stroke(); mg.globalAlpha = 1; }
    // (its two handles, a third of the way down: what you lift it by)
    const hy = tY + (bY - tY) * .35 - lift, hx = r * .2;
    mg.beginPath(); mg.moveTo(cx - hx, hy); mg.lineTo(cx - hx - r * .12, hy); mg.moveTo(cx + hx, hy); mg.lineTo(cx + hx + r * .12, hy); mg.stroke();
    // the pace band: a rail, the gold band at the lift's pace (a touch ahead, so it leads),
    // and a dot where your thumb is: white in the band, red out of it
    const rx = cx + r * .66, yb = cy + r * .55, yt = cy - r * .6, at = (k) => yb - (yb - yt) * Math.max(0, Math.min(1, k));
    mg.strokeStyle = '#3a3d47'; mg.lineWidth = r * .05; mg.lineCap = 'round'; mg.beginPath(); mg.moveTo(rx, yb); mg.lineTo(rx, yt); mg.stroke();
    const bandK = pg + .03, bh = (yb - yt) * .22;
    mg.fillStyle = 'rgba(255,210,63,' + (on || !mdown ? .85 : .45) + ')';
    mg.fillRect(rx - r * .07, at(bandK) - bh / 2, r * .14, bh);
    mg.strokeStyle = '#15171d'; mg.lineWidth = r * .015; mg.strokeRect(rx - r * .07, at(bandK) - bh / 2, r * .14, bh);
    if (mdown) {
      const k = liftK(), ty = at(k);
      mg.fillStyle = on ? '#f4f2ec' : '#ff5a5f'; mg.strokeStyle = '#15171d'; mg.lineWidth = r * .02;
      mg.beginPath(); mg.arc(rx, ty, r * .055, 0, Math.PI * 2); mg.fill(); mg.stroke();
      // (too far ahead: the cone would jerk; too far behind: it stops part way)
      if (k > pg + .3) fault('TOO FAST');
      else if (pg > .03 && pg < .97 && k < pg - .25) fault('KEEP UP');
    }
    // (the ghost thumb rises at the lift's real pace, not a flick)
    if (!mdown) ghost([cx, cy + r * .4, cx, cy - r * .45], false, 3000);
  } else if (mkind === 'chair') {
    // a bar chair under the mesh, two hands: the left thumb holds the mesh up (left half of
    // the pad), the right slides the chair in from the right under it. Let go of the mesh and
    // it drops back down onto the deck; the chair stays where it got to
    const held = meshHeld(), pg = now && typeof now.prog === 'number' && now.prog >= 0 ? Math.min(1, now.prog) : chairK;
    pushShow += (Math.max(pg, chairK) - pushShow) * .2;
    meshUp += ((held && pushShow < .97 ? 1 : 0) - meshUp) * .2;
    const deckY = cy + r * .4, chH = r * .22, done = pushShow >= .97;
    const meshY = done ? deckY - chH : deckY - r * .06 - meshUp * (chH + r * .1);
    mg.fillStyle = '#5d606b'; mg.fillRect(cx - r * .62, deckY, r * 1.24, r * .05);
    // the chair: in from the right to its place under the middle of the mesh
    const chx = cx + r * .55 - pushShow * r * .55;
    mg.strokeStyle = held ? '#ffd23f' : '#c4c0b6'; mg.lineWidth = r * .05; mg.lineCap = 'round';
    mg.beginPath(); mg.moveTo(chx - r * .12, deckY); mg.lineTo(chx, deckY - chH); mg.lineTo(chx + r * .12, deckY); mg.moveTo(chx - r * .1, deckY - chH); mg.lineTo(chx + r * .1, deckY - chH); mg.stroke();
    // the mesh: the bar and its cross wires, sagging onto the deck when nothing holds it
    const sag = held || done ? 0 : r * .04;
    mg.strokeStyle = '#c9a96b'; mg.lineWidth = r * .035;
    mg.beginPath(); mg.moveTo(cx - r * .6, meshY); mg.quadraticCurveTo(cx, meshY + sag, cx + r * .6, meshY); mg.stroke();
    mg.lineWidth = r * .02; for (let i = -2; i <= 2; i++) { mg.beginPath(); mg.arc(cx + i * r * .22, meshY + sag * .5, r * .03, 0, Math.PI * 2); mg.stroke(); }
    // the left hand's spot (hold it there: the mesh goes up), the right hand's slide
    const hx = cx - r * .45, hy = cy - r * .45;
    mg.strokeStyle = held ? '#ffd23f' : 'rgba(244,242,236,.7)'; mg.lineWidth = r * .03; mg.setLineDash(held ? [] : [r * .05, r * .04]);
    mg.beginPath(); mg.arc(hx, hy, r * .14, 0, Math.PI * 2); mg.stroke(); mg.setLineDash([]);
    if (held) { mg.fillStyle = 'rgba(255,210,63,.3)'; mg.beginPath(); mg.arc(hx, hy, r * .14, 0, Math.PI * 2); mg.fill(); }
    if (!done) marrow(cx + r * .62, cy + r * .66, cx + r * .1, cy + r * .66);
    if (!done && !held) ghost([hx, hy, hx, hy], true);
    if (!done && !Object.values(tptr).some(t => t.side > 0)) ghost([cx + r * .55, cy + r * .55, cx + r * .12, cy + r * .55], false, held ? 1100 : 1600);
  } else if ((mkind === 'push' && /fit|seat|feet|stand/.test(vb())) || mkind === 'pinch') {
    // a part pushed home into its place: a pipe, a seal ring, a foot onto its pad. Keep it
    // going till it seats. Or a clamp round the pipe joint, pinched shut with two thumbs (PINCH)
    const pinch = mkind === 'pinch', on = pinch ? Object.keys(tptr).length >= 2 : holdOn(), v = pinch ? 'clamp' : vb(), pg = pinch ? pinchK : (now && typeof now.prog === 'number' && now.prog >= 0 ? Math.min(1, now.prog) : -1);
    if (on && !pinch) pushHold = Math.min(1, pushHold + 1 / 60 / .6);
    // (a part with no progress of its own from the game is home when the push is: the finish plays here)
    if (pg < 0 && pushHold >= 1 && performance.now() - doneAt > 1500) { pushHold = 0; pushShow = 1; finish('push'); }
    pushShow += ((pg >= 0 ? pg : pushHold) - pushShow) * (pinch ? .4 : .18);
    const homeY = cy - r * .3, py = cy + r * .35 - pushShow * (cy + r * .35 - homeY), ink = on ? '#ffd23f' : '#c4c0b6';
    if (/clamp/.test(v)) {
      // the wedge clamp seen looking down the pipe: the pipe end-on (its wall, the concrete in
      // it, the rubber gasket round the joint), and the clamp's two half-rings hinged at the
      // bottom. Open, they're swung apart; your two thumbs push the lugs at the top together
      // and the halves close round the pipe. The wedge rides captive in the left lug, standing
      // up through both lugs once they meet; the next step hammers it down
      clampEnd(cx, cy + r * .14, r, (1 - pushShow) * .5, [ink, ink], [pushShow, pushShow], -2 * r * .42 + r * .03);   // (shut, but sitting high till it's hammered down)
    } else {
      mg.strokeStyle = 'rgba(255,210,63,.8)'; mg.lineWidth = r * .03; mg.setLineDash([r * .06, r * .05]);
      mg.strokeRect(cx - r * .26, homeY - r * .14, r * .52, r * .28); mg.setLineDash([]);
      mg.fillStyle = ink; mg.strokeStyle = ink; mg.lineWidth = r * .06; mg.lineCap = 'round';
      if (/seal/.test(v)) { mg.lineWidth = r * .05; mg.beginPath(); mg.ellipse(cx, py, r * .22, r * .08, 0, 0, Math.PI * 2); mg.stroke(); }
      else if (/feet/.test(v)) { mg.fillStyle = on ? '#ffd23f' : '#ff5a5f'; mg.fillRect(cx - r * .22, py - r * .1, r * .44, r * .2); }
      else { mg.fillRect(cx - r * .12, py - r * .14, r * .24, r * .3); mg.fillStyle = '#5d606b'; mg.fillRect(cx - r * .15, py - r * .16, r * .3, r * .05); }
    }
    if (pinch) {
      // two arrows closing in from the sides, and two ghost thumbs doing it
      // (at the lugs' height: push them together)
      const ly = cy - r * .62;
      if (pinchK < 1) { marrow(cx - r * .8, ly, cx - r * .45, ly); marrow(cx + r * .8, ly, cx + r * .45, ly); }
      if (!on && pinchK < 1) { ghost([cx - r * .7, cy - r * .25, cx - r * .27, cy - r * .25]); ghost([cx + r * .7, cy - r * .25, cx + r * .27, cy - r * .25]); }
    } else {
      marrow(cx + r * .55, cy + r * .4, cx + r * .55, cy - r * .5);
      if (!mdown) ghost([cx, cy + r * .3, cx, cy - r * .3]);
    }
  } else if (mkind === 'shovel') {
    // the heap of extra on the left, the low spot (dashed) on the right: dig in (down), then
    // carry it over and tip it in (up). Each shovelful lands in the low spot and fills it
    const pr = mpad.getBoundingClientRect(), fy = mdown ? Math.max(-r * .5, Math.min(r * .5, myNow - pr.top - h / 2)) : 0;
    const pg = now && now.prog > 0 ? Math.min(1, now.prog) : 0, deckY = cy + r * .5;
    mg.fillStyle = '#9a9da6'; mg.beginPath(); mg.moveTo(cx - r * .62, deckY); mg.quadraticCurveTo(cx - r * .38, cy + r * (.1 + pg * .25), cx - r * .1, deckY); mg.closePath(); mg.fill();
    mg.fillStyle = '#7d8088'; mg.fillRect(cx - r * .62, deckY, r * 1.24, r * .05);
    // the low spot: a dip in the deck, filling as you go
    const lx = cx + r * .3, lw = r * .26;
    mg.fillStyle = '#15171d'; mg.beginPath(); mg.ellipse(lx, deckY + r * .02, lw, r * .08, 0, 0, Math.PI); mg.fill();
    mg.fillStyle = '#9a9da6'; mg.beginPath(); mg.ellipse(lx, deckY + r * .02, lw * Math.min(1, pg + .05), r * .08 * Math.min(1, pg + .05), 0, 0, Math.PI); mg.fill();
    mg.strokeStyle = 'rgba(244,242,236,.7)'; mg.lineWidth = r * .02; mg.setLineDash([r * .04, r * .035]); mg.beginPath(); mg.ellipse(lx, deckY + r * .02, lw, r * .08, 0, 0, Math.PI); mg.stroke(); mg.setLineDash([]);
    const bx = cx - r * .3, by = cy + r * .15 + fy * .6;
    mg.strokeStyle = '#c9a96b'; mg.lineWidth = r * .05; mg.lineCap = 'round';
    mg.beginPath(); mg.moveTo(bx, by); mg.lineTo(bx + r * .42, by - r * .5); mg.stroke();
    mg.fillStyle = '#c4c0b6'; mg.beginPath(); mg.moveTo(bx - r * .14, by); mg.lineTo(bx + r * .06, by - r * .1); mg.lineTo(bx + r * .12, by + r * .08); mg.lineTo(bx - r * .06, by + r * .16); mg.closePath(); mg.fill();
    if (dug) { mg.fillStyle = '#9a9da6'; mg.beginPath(); mg.arc(bx, by + r * .02, r * .08, 0, Math.PI * 2); mg.fill(); }
    // the shovelful in the air: an arc from the blade to the low spot, then a splat
    const ft = (performance.now() - tossAt) / 420;
    if (ft >= 0 && ft < 1) { const fx2 = bx + (lx - bx) * ft, fy2 = (by + (deckY - by) * ft) - Math.sin(ft * Math.PI) * r * .35;
      mg.fillStyle = '#9a9da6'; mg.beginPath(); mg.arc(fx2, fy2, r * .08, 0, Math.PI * 2); mg.fill(); }
    else if (ft >= 1 && ft < 1.05) { snd('splat'); for (let i = 0; i < 6; i++) { const q = -Math.PI * (.2 + Math.random() * .6); parts.push({x: lx, y: deckY - r * .02, vx: Math.cos(q) * 90, vy: Math.sin(q) * 90, life: 0, max: .35, size: 6, rot: 0, c: '#9a9da6', round: true}); } tossAt -= 1000; }
    if (!dug) marrow(cx + r * .62, cy - r * .45, cx + r * .62, cy + r * .4); else marrow(cx + r * .62, cy + r * .4, cx + r * .62, cy - r * .45);
    if (!mdown) ghost([cx + r * .05, cy - r * .3, cx + r * .05, cy + r * .35], true);
  } else if (mkind === 'wave') {
    const on = holdOn(), pr = mpad.getBoundingClientRect(), tn = performance.now();
    const pg = now && now.prog > 0 ? Math.min(1, now.prog) : 0, gold = now && now.gold;
    if (/hose/.test(vb())) {
      // the hose's jet played side to side across the hopper's caked streaks
      const fx = mdown ? Math.max(-r * .5, Math.min(r * .5, mxNow - pr.left - w / 2)) : Math.sin(tn / 500) * r * .3;
      mg.fillStyle = '#5d606b'; mg.beginPath(); mg.moveTo(cx - r * .5, cy - r * .35); mg.lineTo(cx + r * .5, cy - r * .35); mg.lineTo(cx + r * .25, cy + r * .15); mg.lineTo(cx - r * .25, cy + r * .15); mg.closePath(); mg.fill();
      mg.fillStyle = '#8a7a5c'; for (let i = 0; i < 5; i++) { const sx = cx - r * .36 + i * r * .18; mg.globalAlpha = Math.max(0, 1 - pg * 1.2 + (i % 2) * .1); mg.fillRect(sx, cy - r * .31, r * .05, r * .3); } mg.globalAlpha = 1;
      // the nozzle in your hand at the bottom, the jet out of it, and spray where it hits
      const nx = cx + fx * .3, ny = cy + r * .5, hx = cx + fx * .9, hy = cy - r * .15;
      mg.fillStyle = '#2f6fd0'; mg.fillRect(nx - r * .04, ny, r * .08, r * .14);
      mg.strokeStyle = on ? 'rgba(160,210,255,.95)' : 'rgba(160,210,255,.45)'; mg.lineWidth = r * .08; mg.lineCap = 'round';
      mg.beginPath(); mg.moveTo(nx, ny); mg.lineTo(hx, hy); mg.stroke();
      if (on) { mg.fillStyle = 'rgba(200,230,255,.9)'; for (let i = 0; i < 6; i++) { const a = tn / 90 + i * 1.1; mg.beginPath(); mg.arc(hx + Math.cos(a) * r * .1, hy + Math.sin(a) * r * .06 - r * .03, r * .025, 0, Math.PI * 2); mg.fill(); } }
      marrow(cx - r * .5, cy + r * .72, cx + r * .5, cy + r * .72, true);
      if (!mdown) ghost([cx - r * .3, cy + r * .3, cx + r * .3, cy + r * .3], true);
    } else {
      // spotting a truck back: its back end comes down the pad toward the gold mark (the
      // hopper) while you beckon it on; on the mark, hand up flat and let go
      const markY = cy + r * .2, k = Math.min(1, pg / .93), tw = r * (.36 + k * .2);
      const rearY = cy - r * .5 + k * (markY - (cy - r * .5));
      mg.strokeStyle = '#ffd23f'; mg.lineWidth = r * .035; mg.setLineDash([r * .07, r * .05]);
      mg.beginPath(); mg.moveTo(cx - r * .5, markY); mg.lineTo(cx + r * .5, markY); mg.stroke(); mg.setLineDash([]);
      mg.fillStyle = '#5d606b'; mg.fillRect(cx - r * .14, markY + r * .02, r * .28, r * .1);       // (the hopper, under the mark)
      // the agitator from behind: chassis and wheels, the big drum's round back end with its fins, the chute
      mg.fillStyle = '#2b2e36'; mg.fillRect(cx - tw * .55, rearY - tw * .12, tw * .22, tw * .2); mg.fillRect(cx + tw * .33, rearY - tw * .12, tw * .22, tw * .2);
      mg.fillStyle = '#5d606b'; mg.fillRect(cx - tw / 2, rearY - tw * .3, tw, tw * .22);
      mg.fillStyle = '#e4e0d4'; mg.beginPath(); mg.arc(cx, rearY - tw * .62, tw * .4, 0, Math.PI * 2); mg.fill();
      mg.strokeStyle = '#9a978f'; mg.lineWidth = tw * .04; for (let k = 0; k < 3; k++) { const a0 = tn / 700 + k * 2.1; mg.beginPath(); mg.arc(cx, rearY - tw * .62, tw * .26, a0, a0 + 1.2); mg.stroke(); }
      mg.fillStyle = '#9a978f'; mg.beginPath(); mg.arc(cx, rearY - tw * .62, tw * .1, 0, Math.PI * 2); mg.fill();
      mg.fillStyle = '#7d8088'; mg.beginPath(); mg.moveTo(cx - tw * .1, rearY - tw * .3); mg.lineTo(cx + tw * .1, rearY - tw * .3); mg.lineTo(cx + tw * .05, rearY); mg.lineTo(cx - tw * .05, rearY); mg.closePath(); mg.fill();   // (the chute)
      mg.fillStyle = '#ff5a5f'; mg.fillRect(cx - tw / 2, rearY - tw * .3, tw * .12, tw * .08); mg.fillRect(cx + tw / 2 - tw * .12, rearY - tw * .3, tw * .12, tw * .08);
      // the reversing beeper, quicker as it closes on the mark
      if (on && !gold && pg < .97 && tn - beepAt > 650 - k * 480) { beepAt = tn; snd('beep'); }
      const gx = cx - r * .45, gy = cy + r * .5 + (mdown ? Math.max(-r * .12, Math.min(r * .12, (myNow - my0) * .3)) : Math.sin(tn / 300) * r * .06);
      if (gold) {
        // hand up flat: stop (it pulses)
        const pu = 1 + Math.sin(tn / 120) * .08, hr = r * .13 * pu;
        mg.fillStyle = '#f4f2ec'; mg.strokeStyle = '#ffd23f'; mg.lineWidth = r * .03;
        mg.beginPath(); mg.roundRect ? mg.roundRect(cx + r * .3 - hr, cy + r * .38 - hr, hr * 2, hr * 2.2, hr * .4) : mg.rect(cx + r * .3 - hr, cy + r * .38 - hr, hr * 2, hr * 2.2); mg.fill(); mg.stroke();
        for (let i = 0; i < 4; i++) { mg.fillRect(cx + r * .3 - hr + i * hr * .5 + hr * .05, cy + r * .38 - hr * 1.6, hr * .38, hr * .7); }
      } else {
        // your hand, palm up, fingers curling toward you: come back
        const curl = mdown ? Math.max(0, Math.min(1, (myNow - my0) / (r * .4))) : (Math.sin(tn / 300) + 1) / 2;
        mg.fillStyle = on ? '#ffd23f' : '#f4f2ec';
        mg.beginPath(); mg.ellipse(gx, gy, r * .1, r * .075, 0, 0, Math.PI * 2); mg.fill();
        for (let k = 0; k < 4; k++) { const fx2 = gx - r * .075 + k * r * .05, fl = r * (.12 - curl * .07); mg.fillRect(fx2 - r * .018, gy - r * .05 - fl, r * .036, fl); }
        mg.fillRect(gx - r * .03, gy + r * .05, r * .06, r * .16);
        marrow(cx + r * .6, cy - r * .2, cx + r * .6, cy + r * .5);
        if (!mdown) ghost([cx + r * .3, cy - r * .1, cx + r * .3, cy + r * .4], true);
      }
    }
  } else if (mkind === 'shove' || mkind === 'push') {
    // the new section on its rollers: shove it, again and again; it rolls on a little after
    // each shove and slows to a stop when you stop
    const on = mkind === 'shove' ? performance.now() - shoveAt < 450 : holdOn(), pg0 = now && now.prog > 0 ? Math.min(1, now.prog) : 0;
    rollShow += (pg0 - rollShow) * .12; if (Math.abs(pg0 - rollShow) < .002 || pg0 < rollShow - .3) rollShow = pg0;
    const fy = r * .22 - rollShow * r * .5 + (mdown ? Math.max(-r * .06, Math.min(0, (myNow - my0) * .1)) : 0);
    mg.strokeStyle = '#f4f2ec'; mg.lineWidth = r * .03; mg.setLineDash([r * .06, r * .05]);
    mg.beginPath(); mg.moveTo(cx - r * .45, cy - r * .52); mg.lineTo(cx + r * .45, cy - r * .52); mg.stroke(); mg.setLineDash([]);
    mg.fillStyle = '#ff8a8d'; for (const sx2 of [-1, 1]) { mg.beginPath(); mg.moveTo(cx + sx2 * r * .5, cy - r * .52); mg.lineTo(cx + sx2 * r * .38, cy - r * .62); mg.lineTo(cx + sx2 * r * .62, cy - r * .62); mg.closePath(); mg.fill(); }
    // the tower section: a lattice frame, four legs and zig-zag bracing
    const sx = cx - r * .28, sy = cy - r * .2 + fy, sw = r * .56, sh = r * .6;
    mg.strokeStyle = on ? '#ffd23f' : '#c4c0b6'; mg.lineWidth = r * .05; mg.lineCap = 'round';
    mg.beginPath(); mg.moveTo(sx, sy); mg.lineTo(sx, sy + sh); mg.moveTo(sx + sw, sy); mg.lineTo(sx + sw, sy + sh); mg.stroke();
    mg.lineWidth = r * .025; mg.beginPath();
    for (let i = 0; i < 4; i++) { mg.moveTo(sx, sy + sh * i / 4); mg.lineTo(sx + sw, sy + sh * (i + .5) / 4); mg.lineTo(sx, sy + sh * (i + 1) / 4); }
    mg.moveTo(sx, sy); mg.lineTo(sx + sw, sy); mg.moveTo(sx, sy + sh); mg.lineTo(sx + sw, sy + sh); mg.stroke();
    for (let i = -1; i <= 1; i++) {
      const rx = cx + i * r * .22, ry = cy + r * .5, ra = rollShow * 14;
      mg.fillStyle = '#5d606b'; mg.beginPath(); mg.arc(rx, ry, r * .06, 0, Math.PI * 2); mg.fill();
      mg.strokeStyle = '#c4c0b6'; mg.lineWidth = r * .015; mg.beginPath(); mg.moveTo(rx, ry); mg.lineTo(rx + Math.cos(ra) * r * .055, ry + Math.sin(ra) * r * .055); mg.stroke();
    }
    if (mkind === 'shove') {
      // short flicks, again and again: two short arrows, and a ghost thumb flicking in a beat
      marrow(cx + r * .62, cy + r * .5, cx + r * .62, cy + r * .1); marrow(cx + r * .62, cy + r * .05, cx + r * .62, cy - r * .35);
      if (!mdown) ghost([cx, cy + r * .3, cx, cy - r * .05], false, 600);
      // (a thumb pushed up and parked there: that's one shove, not a roll)
      else if (shoved && performance.now() - shoveAt > 900) fault('SHOVE AGAIN');
    } else {
      marrow(cx + r * .55, cy + r * .4, cx + r * .55, cy - r * .5);
      if (!mdown) ghost([cx, cy + r * .3, cx, cy - r * .3]);
    }
  } else if (mkind === 'torque') {
    // the hydraulic torque wrench's dial: hold to run the pump, the needle climbs,
    // lift off in the green (mast_bolts.gd; climb.gd SWEET .. SWEET + SWEET_W). Past it: over-tight
    const k = now && now.prog > 0 ? now.prog : 0, gold = now && now.gold;
    const a0 = Math.PI * .8, a1 = Math.PI * 2.2, ang = (f) => a0 + (a1 - a0) * Math.min(f, 1.12) / 1.12;
    mg.lineWidth = r * .1; mg.lineCap = 'butt';
    mg.strokeStyle = '#3a3d47'; mg.beginPath(); mg.arc(cx, cy, r * .62, a0, a1); mg.stroke();
    mg.strokeStyle = '#4fc36b'; mg.beginPath(); mg.arc(cx, cy, r * .62, ang(.62), ang(.86)); mg.stroke();
    mg.strokeStyle = '#e5383b'; mg.beginPath(); mg.arc(cx, cy, r * .62, ang(.86), a1); mg.stroke();
    mg.fillStyle = '#c9ccd3'; mg.font = 'bold ' + Math.round(r * .14) + 'px sans-serif'; mg.textAlign = 'center';
    mg.fillText('GREEN', cx + Math.cos(ang(.74)) * r * .86, cy + Math.sin(ang(.74)) * r * .86);
    mg.fillText('OVER', cx + Math.cos(ang(1.0)) * r * .86, cy + Math.sin(ang(1.0)) * r * .86);
    mg.save(); mg.translate(cx, cy); mg.rotate(ang(k));
    mg.strokeStyle = gold ? '#ffd23f' : '#f4f2ec'; mg.lineWidth = r * .06; mg.lineCap = 'round';
    mg.beginPath(); mg.moveTo(0, 0); mg.lineTo(r * .55, 0); mg.stroke();
    mg.restore();
    mg.fillStyle = '#e5383b'; mg.beginPath(); mg.arc(cx, cy, r * .1, 0, Math.PI * 2); mg.fill();
    if (!mdown) ghost([cx, cy + r * .3, cx, cy + r * .3]);
  } else if (mkind === 'swing') {
    // the sledgehammer and the pin it drives. Drag down to wind it up (it climbs back over
    // your shoulder as the power builds), let go in the hatched gold and it whips down
    // onto the pin, which steps in.
    const tnow = performance.now(), gold = now && now.gold, px = cx + r * .25, py = cy + r * .05, L = r * .55, A = Math.PI * .8;
    let k = now && now.prog > 0 ? now.prog : 0;
    if (mdown && k <= 0) k = Math.max(0, Math.min(1, (myNow - my0) / (r * .15))) * .06;
    const ss = tnow - swingAt;
    if (ss < 90) k = swingFrom * (1 - (ss / 90) * (ss / 90));
    else if (ss < 330) {
      if (swingAt > 0 && !swingHit) { swingHit = true; if (swingWord) flash(swingWord, swingGood); if (swingGood) beat(); pinIn = Math.min(1, pinIn + (swingGood ? .34 : .04)); shake(swingGood ? 9 : 4); snd(swingGood ? 'clink' : 'tick');
        const [gx, gy, gr] = mcenter(); for (let i = 0; i < (swingGood ? 14 : 4); i++) { const q = -Math.PI / 2 + (Math.random() - .5) * 2.4, sp = swingGood ? 170 : 60; parts.push({x: gx - gr * .3, y: gy + gr * .25, vx: Math.cos(q) * sp, vy: Math.sin(q) * sp, life: 0, max: .45, size: swingGood ? 6 : 9, rot: 0, c: swingGood ? (i % 3 ? '#ffd23f' : '#fff4c2') : '#8a8f98'}); } }
      k = ss < 160 ? 0 : .05 * Math.sin((ss - 160) / 170 * Math.PI);
    } else swingHit = false;
    // the lug plate and the pin standing out of it, less each good blow
    const plateY = py + r * .42;
    mg.fillStyle = '#7d8088'; mg.fillRect(px - L - r * .25, plateY, r * .5, r * .3);
    mg.fillStyle = '#c4c0b6'; mg.fillRect(px - L - r * .07, plateY - (1 - pinIn) * r * .25 - r * .02, r * .14, (1 - pinIn) * r * .25 + r * .02);
    // the arc the head travels, the gold window hatched (climb.gd SWEET .. SWEET + SWEET_W)
    const ang = (e) => Math.PI + A * e;
    mg.lineWidth = r * .07; mg.strokeStyle = '#3a3d47';
    mg.beginPath(); mg.arc(px, py, L, ang(0), ang(1)); mg.stroke();
    mg.strokeStyle = '#ffd23f'; mg.beginPath(); mg.arc(px, py, L, ang(.6), ang(.88)); mg.stroke();
    mg.save(); mg.beginPath(); mg.arc(px, py, L + r * .035, ang(.6), ang(.88)); mg.arc(px, py, L - r * .035, ang(.88), ang(.6), true); mg.closePath(); mg.clip();
    mg.strokeStyle = '#15171d'; mg.lineWidth = r * .02; for (let i = -20; i <= 20; i++) { mg.beginPath(); mg.moveTo(px + i * r * .06, py - r); mg.lineTo(px + i * r * .06 + r * .3, py + r * .2); mg.stroke(); }
    mg.restore();
    mg.strokeStyle = '#f4f2ec'; mg.lineWidth = r * .03;
    for (const e of [.6, .88]) { const q = ang(e); mg.beginPath(); mg.moveTo(px + Math.cos(q) * (L - r * .07), py + Math.sin(q) * (L - r * .07)); mg.lineTo(px + Math.cos(q) * (L + r * .07), py + Math.sin(q) * (L + r * .07)); mg.stroke(); }
    // the hammer: handle from your hands (the dot) out to the head
    mg.fillStyle = '#5d606b'; mg.beginPath(); mg.arc(px, py, r * .07, 0, Math.PI * 2); mg.fill();
    mg.save(); mg.translate(px, py); mg.rotate(A * k);
    mg.strokeStyle = '#c9a96b'; mg.lineWidth = r * .065; mg.lineCap = 'round';
    mg.beginPath(); mg.moveTo(0, 0); mg.lineTo(-L, 0); mg.stroke();
    mg.fillStyle = gold ? '#ffd23f' : '#f4f2ec'; mg.fillRect(-L - r * .09, -r * .17, r * .18, r * .34);
    mg.restore();
    if (!mdown && ss > 260) { marrow(cx + r * .68, cy - r * .35, cx + r * .68, cy + r * .35); ghost([cx + r * .35, cy - r * .3, cx + r * .35, cy + r * .3]); }

  } else if (HOLDS[mkind]) {
    const on = holdOn(), pr = mpad.getBoundingClientRect();
    const fy = mdown ? Math.max(-r * .8, Math.min(r * .8, myNow - pr.top - h / 2)) : 0;
    mg.strokeStyle = on ? '#ffd23f' : '#f4f2ec'; mg.fillStyle = mg.strokeStyle; mg.lineCap = 'round';
    if (mkind === 'steady') {
      // the poker: a rod going into the concrete, bubbles while it's in
      const dip = on ? r * .25 : 0;
      mg.fillStyle = '#5d606b'; mg.fillRect(cx - r * .6, cy + r * .2, r * 1.2, r * .5);
      mg.lineWidth = r * .1; mg.strokeStyle = on ? '#ffd23f' : '#f4f2ec';
      mg.beginPath(); mg.moveTo(cx, cy - r * .7 + dip); mg.lineTo(cx, cy + r * .1 + dip); mg.stroke();
      if (on) { mg.fillStyle = '#f4f2ec'; for (let i = 0; i < 5; i++) { const ph = ((performance.now() / 700) + i / 5) % 1; mg.globalAlpha = 1 - ph; mg.beginPath(); mg.arc(cx + Math.sin(i * 2.1) * r * .4, cy + r * .6 - ph * r * .5, r * .05, 0, Math.PI * 2); mg.fill(); } mg.globalAlpha = 1; }
    } else {
      // the screed board, the broom or the float blade, where your thumb has it
      mg.lineWidth = r * .14;
      const y = cy + (mdown ? fy : -r * .35);
      mg.beginPath(); mg.moveTo(cx - r * .6, y); mg.lineTo(cx + r * .6, y); mg.stroke();
      if (!mdown) {
        const bob = (performance.now() / 900) % 1;
        mg.globalAlpha = .35 * (1 - bob); mg.fillStyle = '#f4f2ec';
        const gy = mkind === 'sweep' ? cy + Math.sin(bob * Math.PI * 2) * r * .4 : cy - r * .3 + r * .7 * bob;
        mg.beginPath(); mg.arc(cx, gy, r * .12, 0, Math.PI * 2); mg.fill(); mg.globalAlpha = 1;
      }
    }
  }
  // every pad: the job's real progress round the rim (green, with a light track), and the finish burst
  const pg = now && typeof now.prog === 'number' ? now.prog : -1;
  if (pg >= 0 && mkind !== 'swing') {
    mg.lineWidth = r * .06; mg.lineCap = 'butt'; mg.strokeStyle = 'rgba(244,242,236,.15)';
    mg.beginPath(); mg.arc(cx, cy, r * .95, 0, Math.PI * 2); mg.stroke();
    const bt = (performance.now() - beatAt) / 260;
    if (bt < 1) mg.lineWidth = r * (.06 + .05 * (1 - bt));
    mg.strokeStyle = bt < 1 ? '#c9f5d3' : '#7cd992'; mg.beginPath(); mg.arc(cx, cy, r * .95, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.min(1, pg)); mg.stroke();
    // (the tip of the ring: a bright tick where this stroke got you to)
    if (bt < 1) { const ea = -Math.PI / 2 + Math.PI * 2 * Math.min(1, pg); mg.fillStyle = '#fff'; mg.globalAlpha = 1 - bt; mg.beginPath(); mg.arc(cx + Math.cos(ea) * r * .95, cy + Math.sin(ea) * r * .95, r * (.05 + .04 * (1 - bt)), 0, Math.PI * 2); mg.fill(); mg.globalAlpha = 1; }
  }
  const dt = (performance.now() - doneAt) / 1100;
  if (dt < 1) {
    mg.globalAlpha = Math.min(.55, (1 - dt) * 2, dt * 6); mg.fillStyle = '#15171d'; mg.beginPath(); mg.arc(cx, cy, r * .92, 0, Math.PI * 2); mg.fill();
    mg.globalAlpha = 1 - dt; mg.strokeStyle = dt < .15 ? '#e9fbe9' : '#7cd992'; mg.lineWidth = r * .12 * (1 - dt);
    mg.beginPath(); mg.arc(cx, cy, r * (.5 + .45 * dt), 0, Math.PI * 2); mg.stroke();
    mg.lineWidth = r * .12; mg.lineCap = 'round'; mg.lineJoin = 'round'; mg.beginPath();
    // (a pop: in from small, a touch past full size, then settles)
    const tp = Math.max(0, dt - .1) / .15, ts = tp <= 0 ? 0 : (tp < 1 ? 1.2 * tp : 1.2 - .2 * Math.min(1, (tp - 1) * 2));
    mg.strokeStyle = '#f4f2ec'; mg.globalAlpha = Math.min(1, (1 - dt) * 2.5);
    mg.save(); mg.translate(cx, cy); mg.scale(ts, ts);
    if (ts > 0) { mg.moveTo(-r * .28, -r * .08); mg.lineTo(-r * .06, r * .14); mg.lineTo(r * .32, -r * .28); mg.stroke(); }
    mg.restore();
    mg.globalAlpha = 1;
  }
}
requestAnimationFrame(drawMove);
document.querySelectorAll('.pausebtn').forEach(pb => {
  pb.addEventListener('pointerdown', (e) => { e.preventDefault(); pb.classList.add('down'); send('d MENU'); buzz(BUZZ.press); });
  pb.addEventListener('pointerup', () => pb.classList.remove('down'));
});
// ---------------------------------------------------------------- the stick: only inside its zone, so it never covers the ticket
const zone = $('zone'), base = $('base'), knob = $('knob'), wedge = $('wedge');
let sid = null, ox = 0, oy = 0, lastSend = 0, vx = 0, vy = 0, atEdge = false, stickTimer = null;
function radius() { return base.getBoundingClientRect().width / 2; }
function setKnob(dx, dy) { knob.style.transform = 'translate(calc(-50% + ' + dx + 'px), calc(-50% + ' + dy + 'px))'; }
function sendStick(force) {
  const t = performance.now();
  if (force || t - lastSend > 33) {
    lastSend = t;
    if (stickTimer) { clearTimeout(stickTimer); stickTimer = null; }
    send('m ' + vx.toFixed(2) + ' ' + vy.toFixed(2));
  } else if (!stickTimer) {
    // (the last position always gets there, so the boom stops where your thumb stopped)
    stickTimer = setTimeout(() => { stickTimer = null; sendStick(true); }, 34 - (t - lastSend));
  }
}
zone.addEventListener('pointerdown', (e) => {
  if (swapOpen || walletOpen) return;
  e.preventDefault();
  if (CRANE[mkind] && !simpleA) { craneZone(e, 'down'); return; }
  // hauling: the stick side is the left hand on the rope (two thumbs, hand over hand)
  if (mkind === 'haul' && !simpleA) { try { zone.setPointerCapture(e.pointerId); } catch (err) {} hptr[e.pointerId] = {y: e.clientY, side: -1, done: false}; return; }
  if ((mkind === 'pinch' || mkind === 'chair') && !simpleA) {
    try { zone.setPointerCapture(e.pointerId); } catch (err) {}
    tptr[e.pointerId] = {x: e.clientX, y: e.clientY, px: e.clientX, x0: e.clientX, side: -1, zone: true, t: performance.now()};
    if (mkind === 'chair') { snd('tick'); buzz(BUZZ.press); }
    return;
  }
  sid = e.pointerId; zone.setPointerCapture(sid);
  const r = zone.getBoundingClientRect(), R = radius();
  // Centre the stick under the thumb, kept inside the zone
  ox = Math.max(r.left + R * .6, Math.min(r.right - R * .6, e.clientX));
  oy = Math.max(r.top + R * .6, Math.min(r.bottom - R * .6, e.clientY));
  base.style.left = (ox - r.left) + 'px'; base.style.top = (oy - r.top) + 'px';
  base.classList.add('on');
  moveStick(e);
});
function moveStick(e) {
  const R = radius();
  let dx = e.clientX - ox, dy = e.clientY - oy;
  // (in a ute the stick only steers: the pedals do the rest)
  if (driving) dy = 0;
  const d = Math.hypot(dx, dy);
  if (d > R) { dx *= R / d; dy *= R / d; }
  setKnob(dx, dy);
  vx = dx / R; vy = dy / R;
  const mag = Math.min(1, d / R);
  wedge.style.opacity = mag;
  wedge.style.transform = 'rotate(' + (Math.atan2(dy, dx) * 180 / Math.PI + 90) + 'deg)';
  if (mag >= 1 && !atEdge) { atEdge = true; buzz(5); }
  if (mag < .9) atEdge = false;
  sendStick(false);
}
zone.addEventListener('pointermove', (e) => { if (cz[e.pointerId]) { craneZone(e, 'move'); return; } if (e.pointerId === sid) moveStick(e); else if (tptr[e.pointerId]) twoMove(e); else haulMove(e); });
function endStick(e) {
  if (e && cz[e.pointerId]) { craneZone(e, e.type === 'pointercancel' ? 'cancel' : 'up'); return; }
  if (e) delete hptr[e.pointerId];
  if (e && tptr[e.pointerId]) { twoUp(e); return; }
  if (e && e.pointerId !== sid) return;
  sid = null; vx = 0; vy = 0; setKnob(0, 0); sendStick(true);
  base.style.left = '50%'; base.style.top = '50%';
  base.classList.remove('on'); wedge.style.opacity = 0;
}
zone.addEventListener('pointerup', endStick);
zone.addEventListener('pointercancel', endStick);
// ---------------------------------------------------------------- CRANE: the op's levers and the dogman's radio
// The crane op works two spring-return levers with 4 notches each way: the left box is the
// slew/trolley lever (left/right = slew, push away = trolley out), the pad is the hoist lever
// (pull toward you = hoist, push away = lower). Let go and a lever springs home: eased home,
// the load stops still; snapped home from notch 3 or 4, it swings and you wait for it.
// 'weight': ease into notch 1 and hold while the slings take up; let go in the gold band.
// 'micro': hold MICRO in the left box and the hoist lever's whole throw is a few centimetres.
// 'radio' (the dogman): hold TALK in the left box and point at the call on the pad; the
// crane only moves while you talk. Close in is "easy". Two quick taps = "STOP, STOP".
const CRANE = {cab: 1, weight: 1, micro: 1, radio: 1};
const czv = document.createElement('canvas'); czv.id = 'zcv'; zone.appendChild(czv); const zg = czv.getContext('2d');
const cchips = document.createElement('div'); cchips.id = 'cchips';
cchips.innerHTML = '<div data-c="hoist">▲ HOIST UP</div><div data-c="lower">▼ LOWER</div>'; document.body.appendChild(cchips);
const cz = {};                 // left-box thumbs (lever / MICRO / TALK)
let cmode = '', clx = 0, cly = 0, clh = 0, clhF = 0, clxF = 0, clyF = 0, czp = null, cpp = null, cpx0 = 0, cpy0 = 0, czx0 = 0, czy0 = 0;
let cdist0 = 0, cprog = 0, cswing = 0, cswingT = 0, cswingA = 0, cload = 0, cgap = 120, cgapV = 0, cbang = 0, cdone = false, cheld = false;
let cptAt = 0, cwPos = 1, cwBase = 1, cwY0 = 0, cwDrag = null, cwTalk = 0, ctalk = false, cpt = null, cptX = 0, cptY = 0, cchip = '', ctaps = [], cwasTalk = 0, cquietAt = -1e9, cover = 0, cpos = 0, clast = performance.now();
let cstopAt = -1e9, cstopped = false, ceasing = false, cstepVb = '', cpeak = 0;
// the call in the ticket's words: which lever, which way, and "easy"
function ccall() {
  const v = vb();
  const easy = /easy|slow/.test(v);
  if (/stop|dog everything/.test(v)) return {ax: 'stop', s: 0, easy};
  if (/free slew|slew brake/.test(v)) return {ax: 'free', s: 0, easy};
  // "hoist/lower" leaves the way to the op (the game's live mm to go shows which)
  if (/hoist\\s*\\/\\s*lower/.test(v)) return {ax: 'h', s: 0, easy};
  if (/\\b(hoist|up)\\b|take the weight/.test(v)) return {ax: 'h', s: 1, easy};
  if (/\\b(lower|down|land)\\b/.test(v)) return {ax: 'h', s: -1, easy};
  if (/\\b(left|right)\\b/.test(v)) return {ax: 'x', s: /\\bright\\b/.test(v) ? 1 : -1, easy};
  if (/\\b(out|in)\\b/.test(v)) return {ax: 'y', s: /\\bin\\b/.test(v) ? -1 : 1, easy};
  return {ax: '', s: 0, easy};
}
function craneAsk(was) {
  const on = !!CRANE[mkind] && !simpleA;
  document.body.classList.toggle('crane', on);
  document.body.classList.toggle('dogr', on && mkind === 'radio' && !cwheel());
  if (!on) {
    if (cmode) { for (const k in cz) delete cz[k]; czp = cpp = cpt = cwDrag = null; clx = cly = clh = 0; ctalk = false; cchip = ''; cchips.querySelectorAll('div').forEach(d => d.classList.remove('on')); send('g crane 0 0 0 0'); }
    cmode = ''; return;
  }
  zone.querySelector('.lbl').textContent = '';
  // (a new step starts the sim fresh; the swing and a lever still held carry over. A step the
  // game sends again with the same words is the same step, unless it carries a new step id)
  const sid = now && now.sid !== undefined ? now.sid : cSid;
  if (mkind !== cmode || vb() !== cstepVb || sid !== cSid) {
    cSid = sid; ctaps = []; stepAt = performance.now(); cdist0 = now && now.dist ? Math.abs(now.dist) : 0;
    cprog = 0; cdone = false; cload = 0; cslack = 0; cwPh = 0; cchkT = 0; cfreeT = 0; cHaltAt = -1e9; cgap = 120; cgapV = 0; cbang = 0; cover = 0; cpos = 0; cstopped = false; ceasing = false; cpeak = 0;
    cstopAt = performance.now(); cwPos = 1; cwTalk = 0;
    cstepVb = vb();
    // live, the game calls the weight in three steps: slack, hold it, take the weight
    if (mkind === 'weight' && clive()) cwPh = /hold it/.test(cstepVb) ? 1 : (/take the weight/.test(cstepVb) ? 2 : 0);
    if (mkind === 'cab' && ccall().ax === 'stop') { buzz(BUZZ.alarm); snd('beep'); shake(6); }
  }
  cmode = mkind;
}
function cnotch(d, step) { return Math.max(-4, Math.min(4, Math.round(d / step))); }
function cbuzzNotch(a, b) { if (a !== b) { buzz(6); snd('tick'); } }
function cstep() { return mcenter()[2] * .22; }
// the left box: lever, MICRO or TALK
function craneZone(e, type) {
  if (type === 'down') {
    try { zone.setPointerCapture(e.pointerId); } catch (err) {}
    cz[e.pointerId] = {x0: e.clientX, y0: e.clientY};
    idleSince = performance.now();
    if (mkind === 'cab' && czp === null) { czp = e.pointerId; czx0 = e.clientX; czy0 = e.clientY; }
    if (mkind === 'micro') { snd('clack'); buzz(BUZZ.press); }
    if (mkind === 'radio') { ctalk = true; snd('beep'); buzz(BUZZ.press); }
    return;
  }
  if (!cz[e.pointerId]) return;
  if (type === 'move') {
    idleSince = performance.now();
    if (e.pointerId === czp && mkind === 'cab') {
      const st = cstep() * .9, nx = cnotch(e.clientX - czx0, st), ny = cnotch(czy0 - e.clientY, st);
      cbuzzNotch(clx, nx); cbuzzNotch(cly, ny); clx = nx; cly = ny;
    }
    return;
  }
  delete cz[e.pointerId];
  if (e.pointerId === czp) { czp = null; if (type !== 'cancel') crelease('l', Math.max(Math.abs(clx), Math.abs(cly))); clx = 0; cly = 0; }
  if (!Object.keys(cz).length && ctalk) { ctalk = false; cquietAt = performance.now(); snd('tick'); }
}
// a lever let go: from notch 3 or 4 it snaps home and the load swings
function crelease(which, n) {
  if (n >= 3 && !cdone && ccall().ax !== 'stop') { cswingA = Math.min(1, n / 4); cswingT = performance.now(); nope('TOO SUDDEN'); snd('creak'); }
}
function cradioCall() {
  if (cchip) return {ax: 'h', s: cchip === 'hoist' ? 1 : -1, easy: false};
  if (cpt === null || performance.now() - cptAt < 200) return null;
  const [cx, cy, r] = mcenter(), dx = cptX - cx, dy = cptY - cy, d = Math.hypot(dx, dy);
  if (d < r * .14) return null;
  const easy = d < r * .52;
  if (Math.abs(dx) > Math.abs(dy)) return {ax: 'x', s: dx > 0 ? 1 : -1, easy};
  return {ax: 'y', s: dy < 0 ? 1 : -1, easy};
}
// the weight wheel: 0.5 t to 6 t; the right one is on the load's tag (from the step: "... 2.5 t")
const CW = [.5, 1, 1.5, 2, 2.5, 3, 3.5, 4, 4.5, 5, 5.5, 6, 6.5, 7, 7.5, 8, 8.5, 9, 9.5, 10];
function cwheel() { return mkind === 'radio' && /weight/.test(vb()); }
function cweight() { const m = /(\\d+(?:\\.\\d+)?)\\s*t\\b/.exec(vb()) || /(\\d+(?:\\.\\d+)?)\\s*t\\b/.exec(String((now && now.weight) || '') + ' t'); return m ? parseFloat(m[1]) : 2.5; }
// the cab's readouts (the game's numbers in the real thing; defaults for a calm day, light load)
let calarm = false, cSid, cslack = 0, cwPh = 0, cchkT = 0, cfreeT = 0, cHaltAt = -1e9, cchipAt = 0;
// how far to go, in mm (the game sends now.dist; the clips use a few metres)
// live: the game owns the move. now.dist is then the game's mm to go (negative = past the
// mark) and now.load the share of the weight on; the page only draws and sends the levers
function clive() { return !!(now && now.live); }
function cldist() { return clive() && typeof now.dist === 'number'; }
function cdist() { return cldist() ? cdist0 : (now && now.dist ? now.dist : (ccall().ax === 'h' ? 3000 : 4000)); }
function clivep() { return cdist0 > 0 ? Math.max(-.25, Math.min(1.25, 1 - now.dist / cdist0)) : 1; }
function cmm(p) { if (cldist()) return Math.max(0, Math.round(Math.abs(now.dist) / 10) * 10); return Math.max(0, Math.round(Math.abs(1 - p) * cdist() / 10) * 10); }
function cwind() { return now && typeof now.wind === 'number' ? now.wind : 14; }
function cwindMax() { return now && now.windMax ? now.windMax : 36; }
function cwindHold() { return cwind() >= cwindMax(); }
// load moment: % of what the crane may lift at this radius; trolleying out raises it
function clm() { const c = ccall(), b = now && typeof now.lm === 'number' ? now.lm : .55, k = now && now.lmOut ? now.lmOut : 0; if (mkind === 'weight') return b * Math.min(1.3, cload); return b + (c.ax === 'y' ? k * c.s * cprog : 0); }
const CNAME = {x1: 'SLEW RIGHT', 'x-1': 'SLEW LEFT', y1: 'TROLLEY OUT', 'y-1': 'TROLLEY IN', h1: 'HOIST UP', 'h-1': 'LOWER'};
mpad.addEventListener('pointerdown', (e) => {
  if (!CRANE[mkind] || simpleA) return;
  idleSince = performance.now();
  if (mkind === 'radio') {
    const n = performance.now();
    ctaps = ctaps.filter(t => n - t < 450); ctaps.push(n);
    // (calling the weight: the pad's a wheel of tonnes; drag it to the tag's weight)
    if (cwheel()) { cwDrag = e.pointerId; cwY0 = e.clientY; cwBase = cwPos; return; }
    if (ctaps.length >= 2) { ctaps = []; cstopCall(); return; }
    cpt = e.pointerId; cptAt = n; cptX = e.clientX; cptY = e.clientY; return;
  }
  cpp = e.pointerId; cpy0 = e.clientY;
});
mpad.addEventListener('pointermove', (e) => {
  if (!CRANE[mkind] || simpleA) return;
  if (e.pointerId === cpt) { cptX = e.clientX; cptY = e.clientY; idleSince = performance.now(); return; }
  if (e.pointerId === cwDrag) {
    idleSince = performance.now();
    const p = Math.max(0, Math.min(CW.length - 1, cwBase + (cwY0 - e.clientY) / (mcenter()[2] * .26)));
    if (Math.round(p) !== Math.round(cwPos)) { buzz(6); snd('tick'); }
    cwPos = p; return;
  }
  if (e.pointerId !== cpp) return;
  idleSince = performance.now();
  const nh = cnotch(e.clientY - cpy0, cstep());
  cbuzzNotch(clh, nh); clh = nh;
});
['pointerup', 'pointercancel'].forEach(t => mpad.addEventListener(t, (e) => {
  if (e.pointerId === cpt) cpt = null;
  if (e.pointerId === cwDrag) { cwDrag = null; cwPos = Math.round(cwPos); }
  if (e.pointerId !== cpp) return;
  cpp = null;
  if (mkind === 'weight' && !cdone && cswing < .12 && e.type !== 'pointercancel') {
    if (cwPh === 2 && cload >= .9 && cload <= 1.15 && clm() < 1) cfinish('WEIGHT ON!');
    else if (cwPh === 0 && cslack > .05 && cslack < 1) nope('NOT TIGHT YET');
    else if (cwPh === 2 && cload > .05 && cload < .9) nope('NOT TIGHT YET');
  }
  if (mkind !== 'weight' && e.type !== 'pointercancel') crelease('h', Math.abs(clh));
  clh = 0;
}));
cchips.querySelectorAll('div').forEach(c => {
  c.addEventListener('pointerdown', (e) => { e.preventDefault(); try { c.setPointerCapture(e.pointerId); } catch (err) {} cchip = c.dataset.c; cchipAt = performance.now(); c.classList.add('on'); idleSince = performance.now(); });
  ['pointerup', 'pointercancel'].forEach(t => c.addEventListener(t, () => { cchip = ''; c.classList.remove('on'); }));
});
// "STOP, STOP": two quick taps on the pad
function cstopCall() {
  send('g radio STOP_STOP 0 0');
  flash('STOP, STOP', true); snd('beep'); buzz(BUZZ.alarm); cpt = null;
  const near = Math.abs(cpos - 1) < .07;
  if (near && !cdone) cfinish('ON THE MARK!');
  else cHaltAt = performance.now();
}
function cright() { if (!flashGood && performance.now() - flashAt < 900) flashAt = -1e9; faultAt = -1e9; }
function cfinish(w) {
  cdone = true; lastVb = vb(); send('g crane_done ' + mkind + ' ' + w.replace(/[^A-Z]/g, '')); finish(mkind); doneWord = w; flashWord = w;
  window.__cdone = (window.__cdone || 0) + 1;
}
// the sim, every frame (the game's side in the real thing: the page only sends the levers)
function craneTick() {
  const n = performance.now(), dt = Math.min(.05, (n - clast) / 1000); clast = n;
  if (!CRANE[mkind] || simpleA) return;
  const c = ccall(), swing = cswingA * Math.exp(-(n - cswingT) / 1400);
  cswing = swing;
  const waiting = swing > .12;
  if (Object.keys(cz).length || cpp !== null || cpt !== null || cchip) idleSince = n;
  if (n - (window.__ctx || 0) > 150) { window.__ctx = n; send('g crane ' + clx + ' ' + cly + ' ' + clh + ' ' + (mkind === 'radio' ? (ctalk ? 1 : 0) : (Object.keys(cz).length ? 1 : 0))); }
  if (mkind === 'radio' && n - (window.__crx || 0) > 150) {
    window.__crx = n; const k = cradioCall();
    send('g radio ' + (ctalk && k ? CNAME[k.ax + k.s].replace(' ', '_') : '-') + ' ' + (ctalk && k && k.easy ? 1 : 0) + ' ' + (cwheel() ? CW[Math.round(cwPos)] : 0));
  }
  if (cdone) return;
  if (mkind === 'cab') {
    if (c.ax === 'stop') {
      // the dogman's called it: let go of both levers
      const held = clx || cly || clh;
      if (!held && n - cstopAt > 150) { cfinish('STOPPED!'); return; }
      if (held && n - cstopAt > 900) fault('NOT STOPPED');
      return;
    }
    if ((clm() >= 1 || cwindHold()) !== calarm) { calarm = !calarm; if (calarm) { buzz(BUZZ.alarm); snd('beep'); } }
    if (c.ax === 'free') {
      // wind park: hold the SLEW BRAKE switch till it flips off, and the jib's free to weathervane
      if (cpp !== null) { cfreeT += dt; if (cfreeT >= .9) cfinish('SLEW BRAKE OFF!'); } else cfreeT = 0;
      return;
    }
    // the crane goes where the levers send it (freedom of movement): the called lever's
    // way runs the load toward the mark, the other way runs it back; the other levers move
    // the crane too and are no fault (real ops combine moves)
    const along = {x: clx, y: cly, h: clh}[c.ax] * c.s;
    const near = Math.abs(cprog - 1) < .08, past = cprog > 1.08;
    if (along < 0 && !past) nope('WRONG WAY');
    if (along > 0 && past) fault('PAST THE MARK');
    if (c.easy && Math.abs(along) > 2) fault('TOO FAST');
    // the overload cut-out stops hoist up and trolley out (lower and trolley in still work);
    // from 90% they go slow. Wind over the limit is an alarm: the op decides to land it.
    const over = clm() >= 1 && (cly > 0 || clh > 0);
    if (over) fault('OVERLOAD');
    const slow = clm() >= .9 && (cly > 0 || clh > 0), spd = slow ? Math.sign(along) * Math.min(1, Math.abs(along)) : along;
    if ((along > 0 && !past) || (along < 0 && past)) { if (!over && !(c.easy && Math.abs(along) > 2)) cright(); }
    if (cldist()) cprog = clivep();
    else if (!waiting && !(over && along > 0)) cprog = Math.max(-.25, Math.min(1.25, cprog + dt * spd / 4 * .45));
    // there: ease it home (a snap from notch 3-4 swings it, and the swing is the wait)
    if (near && !clx && !cly && !clh && !waiting) cfinish(c.ax === 'h' ? (c.s > 0 ? 'HOISTED!' : 'LOWERED!') : (c.ax === 'x' ? 'SLEWED!' : 'TROLLEYED!'));
  } else if (mkind === 'weight') {
    if (clh < 0) nope('WRONG WAY');
    const lim = clh > 0 && clm() >= 1;
    if (lim) fault('OVERLOAD');
    if (cwPh === 0) {
      // take up the slack: notch 1 till the slings come tight, then let go ("hold it")
      if (clh === 1 && !waiting) { cslack = Math.min(1.4, cslack + dt * .7); if (cslack > 1.3) fault('HOLD IT: LET GO'); }
      if (clh >= 2 && !waiting) { cslack = 1; cload = 1.3; cswingA = 1; cswingT = n; nope('TOO HARD'); snd('clack'); shake(8); cwPh = 2; }
      if (clh === 0 && cslack >= 1) { cwPh = 1; cchkT = 0; snd('tick'); }
      return;
    }
    if (cwPh === 1) { cchkT += dt; if (cchkT > 1.4 && !clive()) { cwPh = 2; snd('beep'); buzz(BUZZ.turn); } return; }
    if ((clm() >= 1 || cwindHold()) !== calarm) { calarm = !calarm; if (calarm) { buzz(BUZZ.alarm); snd('beep'); } }
    if (clive() && now.load !== undefined) cload = now.load;
    else if (!waiting && !lim) {
      if (clh === 1) cload = Math.min(1.3, cload + dt * .32);
      if (clh >= 2 && cload < 1.25) { cload = 1.3; cswingA = 1; cswingT = n; nope('TOO HARD'); snd('clack'); shake(8); }
      if (clh === 1 && cload > 1.15) { cswingA = .8; cswingT = n; nope('TOO TIGHT'); }
    }
    // after a snatch the load's off the ground and swinging: wait it out, then it's slung
    if (cload > 1.15 && !waiting && clh === 0 && clm() < 1.3) { cload = 1; cfinish('WEIGHT ON!'); }
  } else if (mkind === 'micro') {
    const micro = Object.keys(cz).length > 0, rate = (micro ? 9 : 90) * Math.abs(clh);
    cgapV = clh < 0 ? -rate : (clh > 0 ? rate : 0);
    if (clh > 0) nope('WRONG WAY');
    if (!micro && clh < 0) fault('HOLD MICRO');
    cgap = Math.min(160, cgap + cgapV * dt);
    if (cgap <= 0) {
      if (rate > 40) { cgap = 70; cbang = n; nope('TOO HARD'); snd('clack'); shake(10); cswingA = .6; cswingT = n; }
      else { cgap = 0; cfinish('LANDED!'); }
    }
  } else if (mkind === 'radio' && cwheel()) {
    // calling the weight: TALK with the wheel stopped on the tag's weight
    const sel = CW[Math.round(cwPos)];
    if (ctalk && cwDrag === null) {
      if (Math.abs(sel - cweight()) > .01) { nope('WRONG WEIGHT'); cwTalk = 0; }
      else { cright(); if ((cwTalk += dt) > .9) cfinish('WEIGHT CALLED!'); }
    } else cwTalk = 0;
  } else if (mkind === 'radio') {
    // the call the dogman's making: TALK held and the thumb on a call
    const k0 = cradioCall(), k = k0 && (k0.ax === 'h' ? cchipAt > cHaltAt : cptAt > cHaltAt) ? k0 : null, talk = ctalk && k;
    if (k && !ctalk && cptAt > cquietAt) fault('NOT TALKING');
    const want = c;
    // (no call in the verb: the dogman picks the calls himself, so there's no wrong call and no mark)
    if (!want.ax) return;
    if (talk && k.ax === want.ax && !(k.s * want.s < 0 && cpos < .93) && cpos <= 1.07) cright();
    if (talk) {
      const right = k.ax === want.ax, sp = (k.easy ? .16 : .42) * dt;
      if (!right) nope('WRONG CALL');
      else {
        if (k.s * want.s < 0 && cpos < .93) nope('WRONG WAY');
        cpos = cldist() ? clivep() : Math.max(-.2, cpos + sp * k.s * want.s);
        if (cpos > 1.07 && k.s * want.s > 0) fault('TOO FAR');
      }
    }
    cpeak = Math.max(cpeak, cpos);
  }
}
setInterval(craneTick, 16);
function craneLabel() {
  const n = performance.now(), c = ccall();
  if (cswing > .12) return 'WAIT FOR THE SWING';
  if (cwindHold() && mkind !== 'radio' && !cdone) return 'WIND ALARM: LAND IT';
  if (mkind === 'cab') { if (c.ax === 'stop') return !cdone ? 'LET GO!' : ''; if (c.ax === 'free') return cpp !== null && !cdone ? 'HOLD…' : ''; if (cprog > 1.08 && !cdone) return 'BRING IT BACK'; if (Math.abs(cprog - 1) < .08 && !cdone) return 'EASE IT HOME'; if ((clm() >= .9 && clm() < 1) && (cly > 0 || clh > 0)) return 'NEAR THE LIMIT: SLOW'; return ''; }
  if (mkind === 'weight') { if (cdone) return ''; if (cwPh === 0) return cslack >= 1 ? 'HOLD IT: LET GO' : (clh === 1 ? 'TAKING UP THE SLACK' : ''); if (cwPh === 1) return 'CHECKING THE SLINGS…'; return cload >= .9 && cload <= 1.15 && clm() < 1 ? 'LET GO!' : (clh === 0 && cload < .05 ? 'TAKE THE WEIGHT' : ''); }
  if (mkind === 'micro') return '';
  if (mkind === 'radio') {
    if (cwheel()) return ctalk && cwDrag === null && !cdone ? '"TAKE THE WEIGHT"' : '';
    const k = cradioCall();
    // (the mm to go is in the ring; the radio says it too, on the TV)
    if (ctalk && k) return k.easy ? '"…EASY"' : '';
    if (!cdone && n - cHaltAt < 4000 && Math.abs(cpos - 1) >= .07) return 'CRANE STOPPED';
    if (!ccall().ax) return '';
    if (!cdone && cpos > 1.07) return '✕ PAST IT: BRING IT BACK';
    if (!cdone && Math.abs(cpos - 1) < .07) return 'TAP TAP: STOP, STOP';
    if (!ctalk && cpos > .05 && n - cquietAt > 500 && !cdone) return 'RADIO QUIET: CRANE STOPPED';
  }
  return '';
}
// ---- drawing
function cleverPad(x, cy, r, n, good, hint) {
  // the hoist lever's gate: LOWER away from you, HOIST toward you, 4 notches each way
  const st = r * .15;
  mg.fillStyle = '#0c0d11'; mg.strokeStyle = '#3a3d46'; mg.lineWidth = r * .02;
  mg.beginPath(); mg.roundRect(x - r * .06, cy - st * 4.4, r * .12, st * 8.8, r * .06); mg.fill(); mg.stroke();
  const ez = ccall().easy && mkind === 'cab';
  for (let i = -4; i <= 4; i++) { mg.strokeStyle = i === 0 ? '#f4f2ec' : (ez && Math.abs(i) > 2 ? '#2a2d36' : (ez ? '#ffd23f' : '#6d6a63')); mg.lineWidth = r * (i === 0 ? .025 : .015); mg.beginPath(); mg.moveTo(x - r * .13, cy + i * st); mg.lineTo(x - r * .08, cy + i * st); mg.moveTo(x + r * .08, cy + i * st); mg.lineTo(x + r * .13, cy + i * st); mg.stroke(); }
  mg.font = '800 ' + Math.round(r * .12) + 'px "Barlow Condensed","Arial Narrow",sans-serif'; mg.textAlign = 'center'; mg.textBaseline = 'middle'; mg.fillStyle = '#c4c0b6';
  mg.fillText('LOWER', x, cy - st * 5.1); mg.fillText('HOIST', x, cy + st * 5.1);
  clhF += (n - clhF) * .35;
  const ky = cy + clhF * st;
  mg.strokeStyle = '#9a978f'; mg.lineWidth = r * .05; mg.beginPath(); mg.moveTo(x, cy); mg.lineTo(x, ky); mg.stroke();
  mg.fillStyle = good === 1 ? '#ffd23f' : (good === -1 ? '#ff5a5f' : '#f4f2ec'); mg.strokeStyle = '#15171d'; mg.lineWidth = r * .025;
  mg.beginPath(); mg.arc(x, ky, r * .1, 0, Math.PI * 2); mg.fill(); mg.stroke();
  if (n) { mg.fillStyle = '#15171d'; mg.font = '800 ' + Math.round(r * .11) + 'px "Barlow Condensed",sans-serif'; mg.fillText(String(Math.abs(n)), x, ky + 1); }
  if (hint && cpp === null && cswing < .12) ghost(hint);
}
// side on: the jib, the trolley, the rope down to the hook and the load (swinging if snapped)
function cside(x0, x1, cy, r, tk, hk, sw, load) {
  const jy = cy - r * .55;
  mg.strokeStyle = '#6d6a63'; mg.lineWidth = r * .03; mg.beginPath(); mg.moveTo(x0, jy); mg.lineTo(x1, jy); mg.stroke();
  for (let i = 0; i < 6; i++) { const a = x0 + (x1 - x0) * i / 6, b = x0 + (x1 - x0) * (i + 1) / 6; mg.lineWidth = r * .012; mg.beginPath(); mg.moveTo(a, jy); mg.lineTo((a + b) / 2, jy - r * .06); mg.lineTo(b, jy); mg.stroke(); }
  const tx = x0 + (x1 - x0) * tk;
  mg.fillStyle = '#c4c0b6'; mg.fillRect(tx - r * .06, jy - r * .01, r * .12, r * .05);
  const len = r * (.25 + .55 * hk), ang = sw * Math.sin(performance.now() / 260) * .45;
  const hx = tx + Math.sin(ang) * len, hy = jy + r * .04 + Math.cos(ang) * len;
  mg.strokeStyle = '#c4c0b6'; mg.lineWidth = r * .015; mg.beginPath(); mg.moveTo(tx, jy + r * .04); mg.lineTo(hx, hy); mg.stroke();
  mg.save(); mg.translate(hx, hy); mg.rotate(-ang);
  mg.strokeStyle = '#ffd23f'; mg.lineWidth = r * .012; mg.beginPath(); mg.moveTo(0, 0); mg.lineTo(-r * .1, r * .1); mg.moveTo(0, 0); mg.lineTo(r * .1, r * .1); mg.stroke();
  mg.fillStyle = load || '#5d606b'; mg.strokeStyle = '#c4c0b6'; mg.lineWidth = r * .015; mg.beginPath(); mg.roundRect(-r * .14, r * .1, r * .28, r * .14, r * .02); mg.fill(); mg.stroke();
  mg.restore();
  return [hx, hy];
}
function drawCrane(cx, cy, r) {
  const c = ccall(), n = performance.now(), sw = cswing;
  const lx = cx - r * .42;
  if (mkind === 'cab') {
    const along = c.ax === 'h' ? clh * c.s : 0;
    const hint = !cdone && c.ax === 'h' && cprog < 1 && !clh ? [lx, cy - c.s * r * .05, lx, cy + c.s * r * .45] : null;
    cleverPad(lx, cy, r, clh, along > 0 ? 1 : (clh && c.ax !== 'h') || along < 0 ? -1 : 0, hint);
    // where the load is: hoist/lower moves the hook, slew/trolley moves it along; the gold dashes are the mark
    const hz = c.ax === 'h', p = Math.max(-.2, Math.min(1.2, cprog));
    const hk = hz ? (c.s > 0 ? 1 - p * .75 : .25 + p * .75) : .55;
    const tk = hz ? .5 : (c.s > 0 ? .15 + p * .7 : .85 - p * .7);
    const x0 = cx - r * .2, x1 = cx + r * .72;
    if (c.ax === 'h' || c.ax === 'y') {
      mg.strokeStyle = '#ffd23f'; mg.lineWidth = r * .02; mg.setLineDash([r * .05, r * .04]); mg.beginPath();
      if (hz) { const ty = cy - r * .51 + r * (.25 + .55 * (c.s > 0 ? .25 : 1)) + r * .17; mg.moveTo(x0 + r * .05, ty); mg.lineTo(x1 - r * .05, ty); }
      else { const tx = x0 + (x1 - x0) * (c.s > 0 ? .85 : .15); mg.moveTo(tx, cy - r * .45); mg.lineTo(tx, cy + r * .6); }
      mg.stroke(); mg.setLineDash([]);
    }
    if (c.ax === 'free') {
      // the slew brake switch: hold it and it flips to OFF; the jib then swings free with the wind
      const sx = cx + r * .25, sy = cy, on = cdone || cfreeT >= .9;
      mg.fillStyle = '#1a1d24'; mg.strokeStyle = '#6d6a63'; mg.lineWidth = r * .02; mg.beginPath(); mg.roundRect(sx - r * .28, sy - r * .14, r * .56, r * .28, r * .14); mg.fill(); mg.stroke();
      const kx = sx + (on ? r * .14 : -r * .14) * 1;
      mg.fillStyle = on ? '#7cd992' : '#ff5a5f'; mg.beginPath(); mg.arc(kx, sy, r * .11, 0, Math.PI * 2); mg.fill();
      mg.font = '800 ' + Math.round(r * .12) + 'px "Barlow Condensed",sans-serif'; mg.textAlign = 'center'; mg.textBaseline = 'middle'; mg.fillStyle = '#c4c0b6';
      mg.fillText('SLEW BRAKE', sx, sy - r * .26); mg.fillStyle = on ? '#7cd992' : '#f4f2ec'; mg.fillText(on ? 'OFF' : 'ON', sx, sy + r * .26);
      if (cpp !== null && !on) { mg.strokeStyle = '#ffd23f'; mg.lineWidth = r * .04; mg.beginPath(); mg.arc(sx, sy, r * .36, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.min(1, cfreeT / .9)); mg.stroke(); }
      if (!cdone && cpp === null) ghost([sx, sy, sx, sy], true, 900);
    } else if (c.ax === 'x') {
      // slewing, seen from above: the jib swings round the mast to the gold mark
      const mx = cx + r * .22, my = cy + r * .22, L = r * .62, a0 = -Math.PI / 2, a1 = a0 + c.s * .9, a = a0 + (a1 - a0) * p;
      mg.fillStyle = '#3a3d46'; mg.fillRect(mx - r * .06, my - r * .06, r * .12, r * .12);
      mg.strokeStyle = '#ffd23f'; mg.lineWidth = r * .02; mg.setLineDash([r * .05, r * .04]); mg.beginPath(); mg.moveTo(mx, my); mg.lineTo(mx + Math.cos(a1) * L * 1.05, my + Math.sin(a1) * L * 1.05); mg.stroke(); mg.setLineDash([]);
      mg.strokeStyle = '#c4c0b6'; mg.lineWidth = r * .05; mg.beginPath(); mg.moveTo(mx - Math.cos(a) * L * .3, my - Math.sin(a) * L * .3); mg.lineTo(mx + Math.cos(a) * L, my + Math.sin(a) * L); mg.stroke();
      const lr = L * .8 + sw * Math.sin(n / 240) * r * .08, la = a + sw * Math.cos(n / 240) * .12;
      mg.fillStyle = '#5d606b'; mg.strokeStyle = '#c4c0b6'; mg.lineWidth = r * .015;
      mg.save(); mg.translate(mx + Math.cos(la) * lr, my + Math.sin(la) * lr); mg.rotate(la); mg.beginPath(); mg.rect(-r * .08, -r * .08, r * .16, r * .16); mg.fill(); mg.stroke(); mg.restore();
    } else cside(x0, x1, cy, r, tk, hk, sw);
    if (c.ax === 'x' || c.ax === 'y' || c.ax === 'h') {
      mg.font = '800 ' + Math.round(r * .14) + 'px "Barlow Condensed",sans-serif'; mg.textAlign = 'center'; mg.textBaseline = 'middle';
      mg.fillStyle = Math.abs(cprog - 1) < .08 ? '#7cd992' : (cprog > 1.08 ? '#ff8a8d' : '#f4f2ec'); mg.fillText(cmm(cprog) + ' mm', cx + r * .3, cy + r * .72);
    }
  } else if (mkind === 'weight') {
    const hint = !cdone && !clh && cwPh !== 1 && cload < .9 && !(cwPh === 0 && cslack >= 1) ? [lx, cy, lx, cy + r * .2] : null;
    cleverPad(lx, cy, r, clh, clh === 1 ? 1 : (clh ? -1 : 0), hint);
    // the load on the ground, slings going tight; the gauge on the right, gold where to let go
    const tight = cwPh === 0 ? Math.min(1, cslack) : 1, off = cload > 1.15 ? 1 : 0;
    if (cwPh === 1) { mg.font = '800 ' + Math.round(r * .14) + 'px "Barlow Condensed",sans-serif'; mg.textAlign = 'center'; mg.fillStyle = '#7cd992'; mg.fillText(cchkT > .5 ? '✓ SLINGS' : '', cx + r * .18, cy - r * .3); mg.fillText(cchkT > 1 ? '✓ LATCH' : '', cx + r * .18, cy - r * .12); }
    const gx = cx + r * .62, gt = cy - r * .5, gb = cy + r * .5, gh = gb - gt, fy = (v) => gb - gh * Math.min(1, v / 1.3);
    const hx = cx + r * .2, groundY = cy + r * .5;
    mg.strokeStyle = '#3a3d46'; mg.lineWidth = r * .02; mg.beginPath(); mg.moveTo(cx - r * .15, groundY); mg.lineTo(cx + r * .5, groundY); mg.stroke();
    const ly = groundY - r * .14 - off * r * .2, ang = sw * Math.sin(n / 240) * .35;
    mg.save(); mg.translate(hx, cy - r * .7); mg.rotate(ang);
    const L = ly - (cy - r * .7);
    mg.strokeStyle = '#c4c0b6'; mg.lineWidth = r * .015; mg.beginPath(); mg.moveTo(0, 0); mg.lineTo(0, L - r * .2); mg.stroke();
    // slings: slack loops till the weight comes on
    mg.strokeStyle = tight >= 1 ? '#ffd23f' : '#c9a96b'; mg.lineWidth = r * .014;
    const sag = (1 - tight) * r * .08;
    mg.beginPath(); mg.moveTo(0, L - r * .2); mg.quadraticCurveTo(-r * .06 - sag, L - r * .1, -r * .11, L); mg.moveTo(0, L - r * .2); mg.quadraticCurveTo(r * .06 + sag, L - r * .1, r * .11, L); mg.stroke();
    mg.fillStyle = '#5d606b'; mg.strokeStyle = '#c4c0b6'; mg.beginPath(); mg.roundRect(-r * .16, L, r * .32, r * .14, r * .02); mg.fill(); mg.stroke();
    mg.restore();
    mg.fillStyle = '#1a1d24'; mg.beginPath(); mg.roundRect(gx - r * .05, gt, r * .1, gh, r * .05); mg.fill();
    mg.fillStyle = '#ffd23f'; mg.fillRect(gx - r * .08, fy(1.15), r * .16, fy(.9) - fy(1.15));
    mg.fillStyle = cload > 1.15 ? '#ff5a5f' : '#f4f2ec'; mg.beginPath(); mg.roundRect(gx - r * .035, fy(cload), r * .07, gb - fy(cload), r * .03); mg.fill();
    mg.font = '800 ' + Math.round(r * .13) + 'px "Barlow Condensed",sans-serif'; mg.textAlign = 'center'; mg.textBaseline = 'middle'; mg.fillStyle = '#f4f2ec';
    mg.fillText((Math.min(cload, 1.3) * cweight()).toFixed(1) + ' t', gx - r * .02, gt - r * .1);
  } else if (mkind === 'micro') {
    const micro = Object.keys(cz).length > 0;
    const hint = !cdone && !clh ? [lx, cy, lx, cy - r * .3] : null;
    cleverPad(lx, cy, r, clh, clh < 0 ? (micro ? 1 : -1) : (clh > 0 ? -1 : 0), hint);
    // the section coming down onto the pins of the one below; the gap counts down
    const px = cx + r * .28, pinTop = cy + r * .12, gy = pinTop - Math.min(160, cgap) / 120 * r * .4;
    mg.fillStyle = '#7d8088'; mg.strokeStyle = '#15171d'; mg.lineWidth = r * .015;
    mg.beginPath(); mg.rect(px - r * .32, pinTop + r * .1, r * .64, r * .3); mg.fill(); mg.stroke();
    mg.fillStyle = '#ffd23f'; mg.fillRect(px - r * .22, pinTop - r * .01, r * .06, r * .12); mg.fillRect(px + r * .16, pinTop - r * .01, r * .06, r * .12);
    const bang = n - cbang < 300 ? (Math.random() - .5) * r * .04 : 0;
    mg.fillStyle = '#5d606b'; mg.strokeStyle = '#c4c0b6'; mg.lineWidth = r * .02;
    mg.beginPath(); mg.rect(px - r * .3 + bang, gy - r * .42, r * .6, r * .42); mg.fill(); mg.stroke();
    mg.strokeStyle = '#c4c0b6'; mg.lineWidth = r * .012; mg.beginPath(); mg.moveTo(px, gy - r * .42); mg.lineTo(px, cy - r * .8); mg.stroke();
    if (cgap > 0) {
      mg.strokeStyle = '#f4f2ec'; mg.lineWidth = r * .012; mg.setLineDash([r * .03, r * .03]); mg.beginPath(); mg.moveTo(px - r * .3, pinTop - r * .01); mg.lineTo(px + r * .3, pinTop - r * .01); mg.stroke(); mg.setLineDash([]);
    }
    mg.font = '800 ' + Math.round(r * .14) + 'px "Barlow Condensed",sans-serif'; mg.textAlign = 'center'; mg.textBaseline = 'middle';
    mg.fillStyle = cgap < 30 ? '#ffd23f' : '#f4f2ec'; mg.fillText(Math.max(0, Math.round(cgap)) + ' mm', px, cy + r * .58);
  } else if (cwheel()) {
    // the load with its weight tag on the left; the wheel of tonnes on the right, the pick in the gold band
    const bx = cx - r * .32, by = cy + r * .08;
    mg.fillStyle = '#5d606b'; mg.strokeStyle = '#c4c0b6'; mg.lineWidth = r * .02; mg.beginPath(); mg.rect(bx - r * .22, by - r * .2, r * .44, r * .4); mg.fill(); mg.stroke();
    mg.strokeStyle = '#c9a96b'; mg.lineWidth = r * .015; mg.beginPath(); mg.moveTo(bx - r * .2, by - r * .2); mg.lineTo(bx, by - r * .5); mg.lineTo(bx + r * .2, by - r * .2); mg.stroke();
    mg.strokeStyle = '#f4f2ec'; mg.lineWidth = r * .01; mg.beginPath(); mg.moveTo(bx + r * .12, by - r * .05); mg.lineTo(bx + r * .16, by + r * .06); mg.stroke();
    mg.save(); mg.translate(bx + r * .16, by + r * .06); mg.rotate(-.12);
    mg.fillStyle = '#ffd23f'; mg.strokeStyle = '#1b1a17'; mg.lineWidth = r * .012; mg.beginPath(); mg.roundRect(-r * .2, 0, r * .4, r * .26, r * .03); mg.fill(); mg.stroke();
    mg.fillStyle = '#1b1a17'; mg.font = '800 ' + Math.round(r * .19) + 'px "Barlow Condensed",sans-serif'; mg.textAlign = 'center'; mg.textBaseline = 'middle';
    mg.fillText(cweight() + ' t', 0, r * .135); mg.restore();
    const wx = cx + r * .35, rh = r * .26;
    mg.save(); mg.beginPath(); mg.roundRect(wx - r * .26, cy - r * .62, r * .52, r * 1.24, r * .08); mg.fillStyle = '#0c0d11'; mg.fill(); mg.clip();
    for (let i = 0; i < CW.length; i++) {
      const y = cy - (i - cwPos) * rh, d = Math.abs(i - cwPos);
      if (d > 2.6) continue;
      mg.globalAlpha = Math.max(.15, 1 - d * .35); mg.fillStyle = '#f4f2ec';
      mg.font = '800 ' + Math.round(r * (d < .5 ? .2 : .15)) + 'px "Barlow Condensed",sans-serif'; mg.textAlign = 'center'; mg.textBaseline = 'middle';
      mg.fillText(CW[i] + ' t', wx, y);
    }
    mg.globalAlpha = 1; mg.restore();
    mg.strokeStyle = ctalk && cwDrag === null ? '#ffd23f' : '#c4c0b6'; mg.lineWidth = r * .025;
    mg.beginPath(); mg.roundRect(wx - r * .28, cy - rh * .5, r * .56, rh, r * .05); mg.stroke();
    if (!cdone && cwDrag === null && !ctalk && Math.abs(CW[Math.round(cwPos)] - cweight()) > .01) { const up = CW[Math.round(cwPos)] < cweight(); ghost([wx, cy + (up ? 1 : -1) * r * .3, wx, cy - (up ? 1 : -1) * r * .3]); }
  } else if (mkind === 'radio') {
    // the ring of calls; the thumb's call lights up while TALK is held. Inside the dashes is "easy".
    const k = cradioCall(), live = ctalk && k;
    const cs = [['TROLLEY OUT', 0, -1], ['TROLLEY IN', 0, 1], ['SLEW', -1, 0], ['SLEW', 1, 0]];
    mg.strokeStyle = '#2a2d36'; mg.lineWidth = r * .015; mg.setLineDash([r * .04, r * .04]); mg.beginPath(); mg.arc(cx, cy, r * .52, 0, Math.PI * 2); mg.stroke(); mg.setLineDash([]);
    // (how far the load's come to the mark, round the rim)
    mg.strokeStyle = '#2a2d36'; mg.lineWidth = r * .05; mg.beginPath(); mg.arc(cx, cy, r * .92, -Math.PI / 2, Math.PI * 1.5); mg.stroke();
    const freeR = !cldist() && (!ccall().ax || clive());   // (no mark to go to: no rim, no mm)
    if (!freeR) { mg.strokeStyle = Math.abs(cpos - 1) < .07 ? '#ffd23f' : (cpos > 1.07 ? '#ff5a5f' : '#f4f2ec'); mg.beginPath(); mg.arc(cx, cy, r * .92, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0, Math.min(1.2, cpos)) / 1.2); mg.stroke(); }
    if (!freeR) { const a = -Math.PI / 2 + Math.PI * 2 / 1.2; mg.strokeStyle = '#ffd23f'; mg.lineWidth = r * .03; mg.beginPath(); mg.moveTo(cx + Math.cos(a) * r * .84, cy + Math.sin(a) * r * .84); mg.lineTo(cx + Math.cos(a) * r * 1.0, cy + Math.sin(a) * r * 1.0); mg.stroke(); }
    mg.font = '800 ' + Math.round(r * .125) + 'px "Barlow Condensed",sans-serif'; mg.textAlign = 'center'; mg.textBaseline = 'middle';
    cs.forEach(([t, dx, dy]) => {
      const on = live && ((dx && k.ax === 'x' && k.s === dx) || (dy && k.ax === 'y' && k.s === -dy));
      const x = cx + dx * r * .68, y = cy + dy * r * .7;
      if (on) { mg.fillStyle = '#ffd23f'; mg.beginPath(); mg.roundRect(x - r * .2, y - r * .13, r * .4, r * .26, r * .05); mg.fill(); }
      mg.fillStyle = on ? '#1b1a17' : '#c4c0b6';
      if (dx) { mg.fillText(t, x, y - r * .05); mg.fillText(dx < 0 ? 'LEFT' : 'RIGHT', x, y + r * .06); } else mg.fillText(t, x, y);
    });
    if (cpt !== null) {
      const pr = mcv.getBoundingClientRect(), ax = cptX - pr.left, ay = cptY - pr.top;
      mg.strokeStyle = live ? '#ffd23f' : '#6d6a63'; mg.lineWidth = r * .06; mg.lineCap = 'round'; mg.beginPath(); mg.moveTo(cx, cy); mg.lineTo(ax, ay); mg.stroke();
    }
    mg.fillStyle = '#f4f2ec'; mg.beginPath(); mg.arc(cx, cy, r * .05, 0, Math.PI * 2); mg.fill();
    if (!freeR) { mg.font = '800 ' + Math.round(r * .13) + 'px "Barlow Condensed",sans-serif'; mg.textAlign = 'center'; mg.textBaseline = 'middle'; mg.fillStyle = Math.abs(cpos - 1) < .07 ? '#ffd23f' : (cpos > 1.07 ? '#ff8a8d' : '#c4c0b6'); mg.fillText(cmm(cpos) + ' mm', cx, cy + r * .2); }
    if (!cdone && cpt === null && !cchip && Math.abs(cpos - 1) >= .07 && cpos < 1) {
      const w = ccall(); if (w.ax === 'x' || w.ax === 'y') { const dx = w.ax === 'x' ? w.s : 0, dy = w.ax === 'y' ? -w.s : 0; ghost([cx + dx * r * .2, cy + dy * r * .2, cx + dx * r * .7, cy + dy * r * .7]); }
    }
  }
  drawZoneCrane();
}
function drawZoneCrane() {
  const w = zone.clientWidth, h = zone.clientHeight;
  if (czv.width !== Math.round(w * dpr)) { czv.width = Math.round(w * dpr); czv.height = Math.round(h * dpr); }
  zg.setTransform(dpr, 0, 0, dpr, 0, 0); zg.clearRect(0, 0, w, h);
  const cx = w / 2, cy = h / 2, R = Math.min(w, h) * .3, c = ccall(), n = performance.now();
  zg.textAlign = 'center'; zg.textBaseline = 'middle';
  if (mkind === 'cab' || mkind === 'weight') {
    // the left master switch: a cross gate, 4 notches each way
    const st = R / 4.4, dim = mkind === 'weight';
    zg.globalAlpha = dim ? .35 : 1;
    zg.fillStyle = '#0c0d11'; zg.strokeStyle = '#3a3d46'; zg.lineWidth = 2;
    zg.beginPath(); zg.roundRect(cx - R, cy - st * .45, R * 2, st * .9, st * .45); zg.fill(); zg.stroke();
    zg.beginPath(); zg.roundRect(cx - st * .45, cy - R, st * .9, R * 2, st * .45); zg.fill(); zg.stroke();
    for (let i = -4; i <= 4; i++) if (i) { zg.fillStyle = c.easy && mkind === 'cab' ? (Math.abs(i) > 2 ? '#2a2d36' : '#ffd23f') : '#6d6a63'; zg.fillRect(cx + i * st - 1, cy + st * .55, 2, st * .3); zg.fillRect(cx + st * .55, cy - i * st - 1, st * .3, 2); }
    zg.font = '800 ' + Math.round(R * .16) + 'px "Barlow Condensed",sans-serif'; zg.fillStyle = '#c4c0b6';
    zg.fillText('TROLLEY OUT', cx, cy - R - R * .14); zg.fillText('TROLLEY IN', cx, cy + R + R * .14);
    zg.fillText('SLEW', cx - R * 1.3, cy - R * .3); zg.fillText('LEFT', cx - R * 1.3, cy - R * .12);
    zg.fillText('SLEW', cx + R * 1.3, cy - R * .3); zg.fillText('RIGHT', cx + R * 1.3, cy - R * .12);
    clxF += (clx - clxF) * .35; clyF += (cly - clyF) * .35;
    const kx = cx + clxF * st, ky = cy - clyF * st;
    const along = c.ax === 'x' ? clx * c.s : (c.ax === 'y' ? cly * c.s : 0);
    zg.strokeStyle = '#9a978f'; zg.lineWidth = R * .08; zg.lineCap = 'round'; zg.beginPath(); zg.moveTo(cx, cy); zg.lineTo(kx, ky); zg.stroke();
    zg.fillStyle = along > 0 ? '#ffd23f' : ((clx || cly) && along <= 0 ? '#ff5a5f' : '#f4f2ec'); zg.strokeStyle = '#15171d'; zg.lineWidth = 3;
    zg.beginPath(); zg.arc(kx, ky, R * .22, 0, Math.PI * 2); zg.fill(); zg.stroke();
    const nn = Math.max(Math.abs(clx), Math.abs(cly));
    if (nn) { zg.fillStyle = '#15171d'; zg.font = '800 ' + Math.round(R * .24) + 'px "Barlow Condensed",sans-serif'; zg.fillText(String(nn), kx, ky + 1); }
    // (the hint: a gold arrow down the arm the call wants)
    if (!dim && (c.ax === 'x' || c.ax === 'y') && !clx && !cly && cprog < 1 && !cdone && cswing < .12 && !(clm() >= 1 && c.ax === 'y' && c.s > 0)) {
      const dx = c.ax === 'x' ? c.s : 0, dy = c.ax === 'y' ? -c.s : 0, t = (n / 900) % 1;
      zg.strokeStyle = '#ffd23f'; zg.lineWidth = R * .1; zg.beginPath(); zg.moveTo(cx + dx * R * .35, cy + dy * R * .35); zg.lineTo(cx + dx * R * .85, cy + dy * R * .85); zg.stroke();
      const ax = cx + dx * R * .95, ay = cy + dy * R * .95, a = Math.atan2(dy, dx);
      zg.fillStyle = '#ffd23f'; zg.beginPath(); zg.moveTo(ax + Math.cos(a) * R * .12, ay + Math.sin(a) * R * .12); zg.lineTo(ax + Math.cos(a + 2.3) * R * .2, ay + Math.sin(a + 2.3) * R * .2); zg.lineTo(ax + Math.cos(a - 2.3) * R * .2, ay + Math.sin(a - 2.3) * R * .2); zg.fill();
      zg.globalAlpha = .5 * (1 - t); zg.fillStyle = '#fff'; zg.beginPath(); zg.arc(cx + dx * R * .8 * t, cy + dy * R * .8 * t, R * .2, 0, Math.PI * 2); zg.fill(); zg.globalAlpha = 1;
    }
    zg.globalAlpha = 1;
  } else if (mkind === 'micro' || mkind === 'radio') {
    const on = Object.keys(cz).length > 0, br = R * .85, t = mkind === 'micro' ? 'MICRO' : 'TALK';
    if (mkind === 'radio') {
      zg.fillStyle = '#2a2d36'; zg.strokeStyle = '#6d6a63'; zg.lineWidth = 3; zg.beginPath(); zg.roundRect(cx - br * 1.15, cy - br * 1.6, br * 2.3, br * 3.1, br * .3); zg.fill(); zg.stroke();
      zg.fillStyle = '#3a3d46'; zg.fillRect(cx - br * .8, cy - br * 2.2, br * .22, br * .7);
      zg.fillStyle = '#7cd992'; zg.beginPath(); zg.roundRect(cx - br * .7, cy - br * 1.35, br * 1.4, br * .55, br * .1); zg.fill();
      zg.fillStyle = '#15171d'; zg.font = '800 ' + Math.round(br * .32) + 'px "Barlow Condensed",sans-serif'; zg.fillText('CH 1', cx, cy - br * 1.07);
      if (on) { zg.strokeStyle = '#ffd23f'; zg.lineWidth = 4; for (let i = 1; i <= 2; i++) { zg.beginPath(); zg.arc(cx + br * 1.2, cy + br * .3, br * .3 * i, -.7, .7); zg.stroke(); } }
    }
    const by = mkind === 'radio' ? cy + br * .3 : cy, rr = mkind === 'radio' ? br * .85 : br;
    zg.fillStyle = on ? '#ffd23f' : '#3a2f0b'; zg.strokeStyle = on ? '#fff4c2' : '#ffd23f'; zg.lineWidth = 4;
    zg.beginPath(); zg.arc(cx, by + (on ? 3 : 0), rr, 0, Math.PI * 2); zg.fill(); zg.stroke();
    if (!on) { zg.fillStyle = '#b17a00'; zg.beginPath(); zg.arc(cx, by + 6, rr, 0, Math.PI); zg.fill(); zg.fillStyle = '#3a2f0b'; zg.beginPath(); zg.arc(cx, by, rr - 2, 0, Math.PI * 2); zg.fill(); zg.strokeStyle = '#ffd23f'; zg.beginPath(); zg.arc(cx, by, rr, 0, Math.PI * 2); zg.stroke(); }
    zg.fillStyle = on ? '#1b1a17' : '#ffd23f'; zg.font = '800 ' + Math.round(rr * .42) + 'px "Barlow Condensed",sans-serif'; zg.fillText(t, cx, by + (on ? 3 : 0));
    const wantHold = !on && !cdone && !(mkind === 'radio' && ccall().ax === 'stop') && !(mkind === 'radio' && cwheel() && Math.abs(CW[Math.round(cwPos)] - cweight()) > .01) && !(mkind === 'radio' && Math.abs(cpos - 1) < .07);
    if (wantHold) {
      const t2 = (n / 1100) % 1, gr = rr * .42 * (1 - .15 * Math.sin(t2 * Math.PI));
      zg.globalAlpha = .75; zg.fillStyle = 'rgba(255,255,255,.42)'; zg.strokeStyle = '#fff'; zg.lineWidth = 3; zg.setLineDash([6, 5]);
      zg.beginPath(); zg.ellipse(cx, by + rr * .55, gr * .8, gr, 0, 0, Math.PI * 2); zg.fill(); zg.stroke(); zg.setLineDash([]); zg.globalAlpha = 1;
    }
  }
  // (the op's readouts across the top of the box: wind and load, gold near the limit, red over it)
  if (mkind === 'cab' || mkind === 'weight' || mkind === 'micro') {
    const rows = [['WIND', cwind() / cwindMax(), Math.round(cwind()) + ' km/h'], ['LOAD', clm(), Math.round(clm() * 100) + '%']];
    const fl = Math.floor(n / 250) % 2;
    rows.forEach(([t, v, val], i) => {
      const y = 16 + i * 24, x0 = 12, x1 = w - 12, bx = x0 + 44, bw = x1 - bx - 66;
      const ink = v >= 1 ? (fl ? '#ff3b2f' : '#ff8a8d') : (v >= .85 ? '#ffd23f' : '#f4f2ec');
      zg.textAlign = 'left'; zg.font = '800 15px "Barlow Condensed",sans-serif'; zg.fillStyle = v >= 1 ? ink : '#c4c0b6'; zg.fillText(t, x0, y);
      zg.fillStyle = '#1a1d24'; zg.fillRect(bx, y - 5, bw, 10);
      zg.fillStyle = 'rgba(255,210,63,.35)'; zg.fillRect(bx + bw * .85 / 1.2, y - 5, bw * .15 / 1.2, 10);
      zg.fillStyle = 'rgba(255,59,47,.35)'; zg.fillRect(bx + bw / 1.2, y - 5, bw * .2 / 1.2, 10);
      zg.fillStyle = ink; zg.fillRect(bx, y - 4, bw * Math.min(1.2, v) / 1.2, 8);
      zg.textAlign = 'right'; zg.fillStyle = ink; zg.fillText(val, x1, y);
    });
    zg.textAlign = 'center';
  }
  // (HOIST UP / LOWER sit under the pad, for the dogman)
  if (mkind === 'radio') {
    const pr = mpad.getBoundingClientRect();
    cchips.style.left = (pr.left + pr.width / 2) + 'px'; cchips.style.top = (pr.bottom + 6) + 'px';
  }
}
// ---------------------------------------------------------------- knocked off: drag the right side to look round
const lookpad = $('lookpad'), ldot = $('ldot');
let lid = null, lpx = 0, lpy = 0, ldx = 0, ldy = 0, lLast = 0, lTimer = null;
function sendLook(force) {
  if (ldx === 0 && ldy === 0) return;
  const t = performance.now();
  if (force || t - lLast > 33) {
    lLast = t;
    if (lTimer) { clearTimeout(lTimer); lTimer = null; }
    // (how far the finger moved since the last one, in phone widths)
    send('rd ' + ldx.toFixed(4) + ' ' + ldy.toFixed(4));
    ldx = 0; ldy = 0;
  } else if (!lTimer) {
    lTimer = setTimeout(() => { lTimer = null; sendLook(true); }, 34 - (t - lLast));
  }
}
function placeDot(e) { const r = lookpad.getBoundingClientRect(); ldot.style.left = (e.clientX - r.left) + 'px'; ldot.style.top = (e.clientY - r.top) + 'px'; }
lookpad.addEventListener('pointerdown', (e) => {
  if (walletOpen || lid !== null) return;
  e.preventDefault(); lid = e.pointerId; lookpad.setPointerCapture(lid);
  lpx = e.clientX; lpy = e.clientY; lookpad.classList.add('on'); placeDot(e);
});
lookpad.addEventListener('pointermove', (e) => {
  if (e.pointerId !== lid) return;
  const W = Math.max(window.innerWidth, window.innerHeight);
  ldx += (e.clientX - lpx) / W; ldy += (e.clientY - lpy) / W;
  lpx = e.clientX; lpy = e.clientY;
  placeDot(e); sendLook(false);
});
function endLook(e) {
  if (e && e.pointerId !== lid) return;
  lid = null; lookpad.classList.remove('on');
  sendLook(true);
}
lookpad.addEventListener('pointerup', endLook);
lookpad.addEventListener('pointercancel', endLook);
// ---------------------------------------------------------------- knocked off, in a ute: the pedals (slide up for more)
let driving = false, gasV = 0, brkV = 0, pLast = 0, pTimer = null;
function sendPedals(force) {
  const t = performance.now();
  if (force || t - pLast > 33) {
    pLast = t;
    if (pTimer) { clearTimeout(pTimer); pTimer = null; }
    send('pd ' + gasV.toFixed(2) + ' ' + brkV.toFixed(2));
  } else if (!pTimer) {
    pTimer = setTimeout(() => { pTimer = null; sendPedals(true); }, 34 - (t - pLast));
  }
}
function pedal(id, lo, set, sendFn) {
  sendFn = sendFn || sendPedals;
  const el = $(id), pf = el.querySelector('.pf');
  let pid = null;
  const at = (e) => {
    const r = el.getBoundingClientRect();
    const k = Math.max(0, Math.min(1, (r.bottom - e.clientY) / r.height));
    const v = lo + (1 - lo) * k;
    pf.style.height = (v * 100) + '%';
    set(v); sendFn(false);
  };
  const up = (e) => {
    if (pid === null || (e && e.pointerId !== pid)) return;
    pid = null; el.classList.remove('down'); pf.style.height = '0';
    set(0); sendFn(true);
  };
  el.addEventListener('pointerdown', (e) => {
    e.preventDefault(); pid = e.pointerId;
    try { el.setPointerCapture(pid); } catch (err) {}
    el.classList.add('down'); buzz(BUZZ.press); at(e);
  });
  el.addEventListener('pointermove', (e) => { if (e.pointerId === pid) at(e); });
  el.addEventListener('pointerup', up);
  el.addEventListener('pointercancel', up);
  el.addEventListener('lostpointercapture', up);
}
pedal('gas', .3, (v) => { gasV = v; });
pedal('brake', .5, (v) => { brkV = v; });
// On the boom remote: the SPEED bar rides the gas pedal's channel (no brake)
let spdV = 0, sLast = 0, sTimer = null;
function sendSpeed(force) {
  const t = performance.now();
  if (force || t - sLast > 33) {
    sLast = t;
    if (sTimer) { clearTimeout(sTimer); sTimer = null; }
    send('pd ' + spdV.toFixed(2) + ' 0');
  } else if (!sTimer) {
    sTimer = setTimeout(() => { sTimer = null; sendSpeed(true); }, 34 - (t - sLast));
  }
}
pedal('speed', .2, (v) => { spdV = v; }, sendSpeed);
// ---------------------------------------------------------------- knocked off: the 4x4 dash, and back to work
$('dd').addEventListener('pointerdown', (e) => { e.preventDefault(); send('dash drive'); buzz(BUZZ.press); });
$('dl').addEventListener('pointerdown', (e) => { e.preventDefault(); send('dash lock'); buzz(BUZZ.press); });
const rb = $('rback');
rb.addEventListener('pointerdown', (e) => { e.preventDefault(); try { rb.setPointerCapture(e.pointerId); } catch (err) {} rb.classList.add('down'); send('d B'); buzz(BUZZ.press); });
const rbUp = () => { if (!rb.classList.contains('down')) return; rb.classList.remove('down'); send('u B'); };
rb.addEventListener('pointerup', rbUp);
rb.addEventListener('pointercancel', rbUp);
rb.addEventListener('lostpointercapture', rbUp);
// The labels by A and X while knocked off (what they do right now)
['A', 'X'].forEach(b => { const l = document.createElement('div'); l.className = 'rl'; $(b).appendChild(l); });
function rlab(b, text) { $(b).querySelector('.rl').textContent = text; }
function onRoam(j) {
  const drv = j.m === 'drive';
  if (drv !== driving) {
    driving = drv;
    document.body.classList.toggle('drive', drv);
    if (!drv && (gasV || brkV)) { gasV = 0; brkV = 0; sendPedals(true); }
    if (sid !== null) endStick();
  }
  if (!j.m) { $('zone').querySelector('.lbl').textContent = 'Stick'; $('A').classList.remove('rgold'); return; }
  $('zone').querySelector('.lbl').textContent = drv ? 'Steer' : 'Move · push to the edge to run';
  rlab('A', drv ? (j.winch ? 'HOLD: WINCH' : 'HANDBRAKE') : 'JUMP');
  rlab('X', drv ? (j.dig ? 'GET OUT: DIG' : 'GET OUT') : (j.near === 'ute' ? 'GET IN' : (j.near === 'boat' ? 'ALL ABOARD' : '')));
  $('A').classList.toggle('rgold', drv && !!j.winch);
  if (!drv) return;
  $('dd').querySelector('b').textContent = j.drive || '';
  $('dd').classList.toggle('on', j.drive === '4L' || j.drive === 'MUD');
  $('dl').style.display = j.has_lock ? '' : 'none';
  $('dl').classList.toggle('on', !!j.lock);
  $('dl').querySelector('small').textContent = j.lock ? 'LOCKED · TAP: OUT' : 'TAP: REAR DIFF';
  $('dp').querySelector('b').textContent = j.psi + ' PSI';
  $('dp').querySelector('small').textContent = j.air ? 'AIRING…' : (j.low ? 'HOLD: PUMP UP' : 'HOLD: AIR DOWN');
}
// ---------------------------------------------------------------- hold-to-confirm buttons: fill with concrete, then set
function holdButton(el, ms, done) {
  let t0 = 0, raf = 0;
  const fill = el.querySelector('.fill');
  const tick = () => {
    const k = Math.min(1, (performance.now() - t0) / ms);
    if (fill) fill.style.width = (k * 100) + '%';
    if (k >= 1) { stop(false); stars(el, 16); buzz(BUZZ.done); done(); return; }
    raf = requestAnimationFrame(tick);
  };
  const stop = (reset) => { cancelAnimationFrame(raf); t0 = 0; el.classList.remove('down'); if (fill && reset !== false) fill.style.width = '0'; };
  el.addEventListener('pointerdown', (e) => { e.preventDefault(); if (el.disabled) return; try { el.setPointerCapture(e.pointerId); } catch (err) {} t0 = performance.now(); el.classList.add('down'); buzz(BUZZ.press); tick(); });
  el.addEventListener('pointerup', () => stop());
  el.addEventListener('pointercancel', () => stop());
}
holdButton($('dp'), 600, () => send('dash air'));
// ---------------------------------------------------------------- lobby
function jobCard(r, cls, extra) {
  return '<button class="job ' + cls + '" data-id="' + r.id + '" style="--c:#' + r.col + '"><span class="n"><span class="sq">' + hat(r.id, '#' + r.col, false) + '</span>' + esc(r.name) + extra + '</span>' +
    (r.ask ? '<span class="q">' + esc(r.ask) + '</span>' : '') + '<span class="w">' + esc(r.line) + '</span></button>';
}
function drawLobby() {
  if (!roster.length) return;
  $('lp').textContent = 'P' + me.p; $('lp').style.background = '#' + me.pc;
  const people = roster.filter(r => r.p > 0), lockedN = people.filter(r => r.lock).length;
  $('lsub').textContent = lockedN + ' of ' + people.length + ' locked · bots take the rest';
  // (a heading per trade, its seats under it: the seat's name on the card)
  let lastTrade = '';
  $('ljobs').innerHTML = roster.map(r0 => {
    const r = Object.assign({}, r0, {name: r0.seat || r0.name});
    let head = '';
    if (r.trade && r.trade !== lastTrade) {
      lastTrade = r.trade;
      const n = roster.filter(q => q.trade === r.trade).length, open = roster.filter(q => q.trade === r.trade && !q.p).length;
      head = '<div class="lt" style="--c:#' + r.col + '"><b>' + esc(r.trade) + '</b><span>' + n + ' seats · ' + (open ? open + ' open, bots in them' : 'full') + '</span></div>';
    }
    if (r.p === me.p) return head + jobCard(r, 'mine', '<span class="ptag" style="background:#' + r.pc + '">P' + r.p + '</span>');
    if (r.p > 0) return head + jobCard(r, 'taken', '<span class="ptag" style="background:#' + r.pc + '">P' + r.p + (r.lock ? ' ' + LOCK : '') + '</span>');
    return head + jobCard(r, '', '<span class="lbot">bot · ' + esc(r.who) + '</span>');
  }).join('');
  const m = mine();
  if (m) { $('ln').textContent = m.name; document.documentElement.style.setProperty('--job', '#' + m.col); $('lhat').innerHTML = hatInner(m.id, '#' + m.col, true); }
  $('lk').textContent = 'P' + me.p + ' · LOCKED IN';
  $('crewlist').innerHTML = roster.map(r => '<div class="cl' + (r.p === me.p ? ' me' : (r.p ? '' : ' bot')) + '"><i style="background:#' + r.col + '"></i><span>' + esc(r.name) + '</span>' + (r.p ? '<span class="ptag" style="background:#' + r.pc + '">P' + r.p + (r.p === me.p ? ' · you' : '') + '</span>' : '<span style="font-size:3vmin;flex-grow:0">bot · ' + esc(r.who) + '</span>') + '</div>').join('');
}
$('ljobs').addEventListener('pointerdown', (e) => {
  const b = e.target.closest('.job'); if (!b || b.classList.contains('taken')) { if (b) buzz(BUZZ.missed); return; }
  send('pick ' + b.dataset.id); buzz(BUZZ.press);
});
holdButton($('lockgo'), 800, () => send('lock'));
$('newbie').addEventListener('pointerdown', (e) => { e.preventDefault(); send('new ' + (learner ? '0' : '1')); buzz(BUZZ.press); });
$('unlock').addEventListener('pointerdown', (e) => { e.preventDefault(); send('unlock'); buzz(BUZZ.press); });
$('cprev').addEventListener('pointerdown', (e) => { e.preventDefault(); send('char -1'); buzz(BUZZ.press); });
$('cnext').addEventListener('pointerdown', (e) => { e.preventDefault(); send('char 1'); buzz(BUZZ.press); });
function setCount(c, first) {
  $('count').textContent = c > 0 ? c : '';
  $('startgo').style.display = c > 0 && first ? '' : 'none';
  const tail = ' Once you’re on site you can swap to any job a bot is doing.';
  $('cnote').textContent = (c > 0 ? (first ? 'Everyone’s in. Hold START when the crew’s ready, or it starts on its own.' : 'Everyone’s in. The first player holds START, or it starts on its own.') : 'Waiting for the rest of the crew to lock in.') + tail;
}
holdButton($('startgo'), 800, () => send('start'));
// ---------------------------------------------------------------- swap jobs on site
let swapOpen = false, swapPick = '';
$('thead').addEventListener('pointerdown', (e) => { e.preventDefault(); if (screen === 'play') openSwap(); });
$('smoko').addEventListener('pointerdown', (e) => { const b = e.target.closest('button'); if (!b || $('smoko').classList.contains('lock')) return; e.preventDefault(); send('order ' + b.dataset.id); buzz(BUZZ.press); });
$('swapx').addEventListener('pointerdown', (e) => { e.preventDefault(); closeSwap(); });
function openSwap() { swapOpen = true; swapPick = ''; endStick(); $('swap').classList.add('on'); $('zone').classList.add('off'); drawSwap(); buzz(BUZZ.press); }
function closeSwap() { swapOpen = false; $('swap').classList.remove('on'); $('zone').classList.remove('off'); }
function drawSwap() {
  if (!swapOpen) return;
  $('jobs').innerHTML = roster.map(r => {
    if (r.p === me.p) return '<div class="job mine" style="--c:#' + r.col + '"><span class="n">' + hat(r.icon || r.id, '#' + r.col, true) + esc(r.name) + '</span><span class="w">you, P' + r.p + '</span></div>';
    if (r.botseat) return '<div class="job taken" style="--c:#' + r.col + '"><span class="n">' + LOCK + esc(r.name) + '</span><span class="w">' + esc(r.line) + '</span></div>';
    if (r.p > 0) return '<div class="job taken" style="--c:#' + r.col + '"><span class="n">' + LOCK + esc(r.name) + '<span class="ptag" style="background:#' + r.pc + '">P' + r.p + '</span></span><span class="w">' + esc(r.who) + '</span></div>';
    return '<button class="job' + (r.id === swapPick ? ' pick' : '') + '" data-id="' + r.id + '" style="--c:#' + r.col + '"><span class="n">' + hat(r.icon || r.id, '#' + r.col, true) + esc(r.name) + '</span><span class="w">bot ' + esc(r.who) + ' · ' + esc(r.line) + '</span></button>';
  }).join('');
  const free = roster.filter(r => !r.p && !r.botseat).length;
  $('swapgo').disabled = !swapPick;
  $('swapnote').textContent = free ? 'Tap a job a bot’s doing, then hold to swap. Your chibi stands still while this is open.' : 'Every job has a player on it right now.';
}
$('jobs').addEventListener('pointerdown', (e) => { const b = e.target.closest('button.job'); if (!b) return; swapPick = b.dataset.id; drawSwap(); buzz(BUZZ.press); });
holdButton($('swapgo'), 700, () => { if (swapPick) send('swap ' + swapPick); closeSwap(); });
// ---------------------------------------------------------------- sign the slab
// The square on the phone is the player's square in the slab: points go to
// the game 0..1 across it, a few a second, and it draws the grooves.
let signDone = false, inkLast = null, inkSent = 0;
const slab = $('slab'), sctx = slab.getContext('2d');
function startSign() {
  const r = slab.getBoundingClientRect(), d = Math.min(2, window.devicePixelRatio || 1);
  slab.width = r.width * d; slab.height = r.height * d;
  sctx.clearRect(0, 0, slab.width, slab.height);
  signDone = false; inkLast = null; buzz(BUZZ.turn);
}
function inkAt(e) { const r = slab.getBoundingClientRect(); return [Math.max(0, Math.min(1, (e.clientX - r.left) / r.width)), Math.max(0, Math.min(1, (e.clientY - r.top) / r.height))]; }
function inkLine(a, b) {
  const w = slab.width;
  sctx.lineCap = 'round'; sctx.lineJoin = 'round';
  sctx.strokeStyle = 'rgba(205,199,188,.9)'; sctx.lineWidth = w * 0.05;
  sctx.beginPath(); sctx.moveTo(a[0] * w + w * 0.006, a[1] * w + w * 0.006); sctx.lineTo(b[0] * w + w * 0.006, b[1] * w + w * 0.006); sctx.stroke();
  sctx.strokeStyle = 'rgba(92,87,79,.95)'; sctx.lineWidth = w * 0.04;
  sctx.beginPath(); sctx.moveTo(a[0] * w, a[1] * w); sctx.lineTo(b[0] * w, b[1] * w); sctx.stroke();
}
slab.addEventListener('pointerdown', (e) => { if (signDone) return; e.preventDefault(); slab.setPointerCapture(e.pointerId); inkLast = inkAt(e); inkLine(inkLast, inkLast); send('ink ' + inkLast[0].toFixed(3) + ' ' + inkLast[1].toFixed(3)); buzz(BUZZ.press); });
slab.addEventListener('pointermove', (e) => {
  if (signDone || !inkLast) return;
  const p = inkAt(e);
  if (Math.hypot(p[0] - inkLast[0], p[1] - inkLast[1]) < 0.012) return;
  inkLine(inkLast, p); inkLast = p;
  const t = performance.now();
  if (t - inkSent > 25) { inkSent = t; send('ink ' + p[0].toFixed(3) + ' ' + p[1].toFixed(3)); }
});
function inkUp() { if (inkLast) { send('ink ' + inkLast[0].toFixed(3) + ' ' + inkLast[1].toFixed(3)); send('inkup'); } inkLast = null; }
slab.addEventListener('pointerup', inkUp);
slab.addEventListener('pointercancel', inkUp);
$('sgclr').addEventListener('click', () => { if (signDone) return; sctx.clearRect(0, 0, slab.width, slab.height); send('inkclr'); buzz(BUZZ.press); });
$('sgok').addEventListener('click', () => { if (signDone) return; send('inkok'); signDone = true; buzz(BUZZ.done); });

// ---------------------------------------------------------------- full screen and the first tap
const de = document.documentElement;
const standalone = (window.navigator.standalone === true) || matchMedia('(display-mode: fullscreen), (display-mode: standalone)').matches;
const canFs = !!(de.requestFullscreen || de.webkitRequestFullscreen);
const isIOS = /iPad|iPhone|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
if (isIOS && !standalone) $('ios').style.display = 'block';
function goFull() {
  if (standalone) return;
  const f = de.requestFullscreen || de.webkitRequestFullscreen;
  if (f) { try { const r = f.call(de, {navigationUI: 'hide'}); if (r && r.catch) r.catch(() => {}); } catch (e) {} }
  const so = window.screen.orientation; if (so && so.lock) so.lock('landscape').catch(() => {});
}
const fsBtn = $('fs');
function fsShow() { fsBtn.style.display = (canFs && !isIOS && !standalone && !(document.fullscreenElement || document.webkitFullscreenElement)) ? 'flex' : 'none'; }
document.addEventListener('fullscreenchange', fsShow);
document.addEventListener('webkitfullscreenchange', fsShow);
fsBtn.addEventListener('pointerdown', (e) => { e.preventDefault(); goFull(); });
// ---------------------------------------------------------------- keeping the phone awake
// The Wake Lock API only works on https pages, and the game serves this page
// over plain http on the home Wi-Fi, so it falls back to what NoSleep.js
// does: a tiny silent video playing on a loop, out of sight, which phones
// treat as "something's playing" and don't dim the screen for.
let lock = null;
const awake = document.createElement('video');
awake.setAttribute('playsinline', ''); awake.setAttribute('muted', ''); awake.muted = true; awake.loop = true;
awake.setAttribute('title', 'Keeping the screen on');
awake.style.cssText = 'position:fixed;left:0;top:0;width:2px;height:2px;opacity:0.01;pointer-events:none;z-index:-1';
for (const [t, d] of [['video/mp4', 'AAAAIGZ0eXBpc29tAAACAGlzb21pc28yYXZjMW1wNDEAAAc0bW9vdgAAAGxtdmhkAAAAAAAAAAAAAAAAAAAD6AAAJxAAAQAAAQAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAAABAAAAAAAAAAAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAwAAApl0cmFrAAAAXHRraGQAAAADAAAAAAAAAAAAAAABAAAAAAAAJxAAAAAAAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAAABAAAAAAAAAAAAAAAAAABAAAAAABAAAAAQAAAAAAAkZWR0cwAAABxlbHN0AAAAAAAAAAEAACcQAAAAAAABAAAAAAIRbWRpYQAAACBtZGhkAAAAAAAAAAAAAAAAAABAAAACgABVxAAAAAAALWhkbHIAAAAAAAAAAHZpZGUAAAAAAAAAAAAAAABWaWRlb0hhbmRsZXIAAAABvG1pbmYAAAAUdm1oZAAAAAEAAAAAAAAAAAAAACRkaW5mAAAAHGRyZWYAAAAAAAAAAQAAAAx1cmwgAAAAAQAAAXxzdGJsAAAAuHN0c2QAAAAAAAAAAQAAAKhhdmMxAAAAAAAAAAEAAAAAAAAAAAAAAAAAAAAAABAAEABIAAAASAAAAAAAAAABFUxhdmM2MC4zMS4xMDIgbGlieDI2NAAAAAAAAAAAAAAAGP//AAAALmF2Y0MBQsAK/+EAFmdCwArZHsBEAAADAAQAAAMACDxImSABAAVoy4PEyAAAABBwYXNwAAAAAQAAAAEAAAAUYnRydAAAAAAAAAJQAAACUAAAABhzdHRzAAAAAAAAAAEAAAAKAABAAAAAABRzdHNzAAAAAAAAAAEAAAABAAAAHHN0c2MAAAAAAAAAAQAAAAEAAAABAAAAAQAAADxzdHN6AAAAAAAAAAAAAAAKAAACiQAAAAsAAAALAAAACgAAAAoAAAAKAAAACgAAAAoAAAAKAAAACgAAADhzdGNvAAAAAAAAAAoAAAd5AAAKIgAACk0AAAp4AAAKogAACswAAAryAAALHAAAC0YAAAtwAAADxXRyYWsAAABcdGtoZAAAAAMAAAAAAAAAAAAAAAIAAAAAAAAnEAAAAAAAAAAAAAAAAQEAAAAAAQAAAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAACRlZHRzAAAAHGVsc3QAAAAAAAAAAQAAJxAAAAQAAAEAAAAAAz1tZGlhAAAAIG1kaGQAAAAAAAAAAAAAAAAAAB9AAAE8gFXEAAAAAAAtaGRscgAAAAAAAAAAc291bgAAAAAAAAAAAAAAAFNvdW5kSGFuZGxlcgAAAALobWluZgAAABBzbWhkAAAAAAAAAAAAAAAkZGluZgAAABxkcmVmAAAAAAAAAAEAAAAMdXJsIAAAAAEAAAKsc3RibAAAAH5zdHNkAAAAAAAAAAEAAABubXA0YQAAAAAAAAABAAAAAAAAAAAAAQAQAAAAAB9AAAAAAAA2ZXNkcwAAAAADgICAJQACAASAgIAXQBUAAAAAAB9AAAABCgWAgIAFFYhW5QAGgICAAQIAAAAUYnRydAAAAAAAAB9AAAABCgAAACBzdHRzAAAAAAAAAAIAAABPAAAEAAAAAAEAAACAAAAAQHN0c2MAAAAAAAAABAAAAAEAAAABAAAAAQAAAAIAAAAIAAAAAQAAAAcAAAAHAAAAAQAAAAgAAAAIAAAAAQAAAVRzdHN6AAAAAAAAAAAAAABQAAAAFQAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAAEAAAABAAAAAQAAAA8c3RjbwAAAAAAAAALAAAHZAAACgIAAAotAAAKWAAACoIAAAqsAAAK1gAACvwAAAsmAAALUAAAC3oAAAAac2dwZAEAAAByb2xsAAAAAgAAAAH//wAAABxzYmdwAAAAAHJvbGwAAAABAAAAUAAAAAEAAABidWR0YQAAAFptZXRhAAAAAAAAACFoZGxyAAAAAAAAAABtZGlyYXBwbAAAAAAAAAAAAAAAAC1pbHN0AAAAJal0b28AAAAdZGF0YQAAAAEAAAAATGF2ZjYwLjE2LjEwMAAAAAhmcmVlAAAEPm1kYXTeAgBMYXZjNjAuMzEuMTAyAAIwQA4AAAJyBgX//27cRem95tlIt5Ys2CDZI+7veDI2NCAtIGNvcmUgMTY0IHIzMTA4IDMxZTE5ZjkgLSBILjI2NC9NUEVHLTQgQVZDIGNvZGVjIC0gQ29weWxlZnQgMjAwMy0yMDIzIC0gaHR0cDovL3d3dy52aWRlb2xhbi5vcmcveDI2NC5odG1sIC0gb3B0aW9uczogY2FiYWM9MCByZWY9MyBkZWJsb2NrPTE6LTM6LTMgYW5hbHlzZT0weDE6MHgxMTEgbWU9aGV4IHN1Ym1lPTcgcHN5PTEgcHN5X3JkPTIuMDA6MC43MCBtaXhlZF9yZWY9MSBtZV9yYW5nZT0xNiBjaHJvbWFfbWU9MSB0cmVsbGlzPTEgOHg4ZGN0PTAgY3FtPTAgZGVhZHpvbmU9MjEsMTEgZmFzdF9wc2tpcD0xIGNocm9tYV9xcF9vZmZzZXQ9LTQgdGhyZWFkcz0xIGxvb2thaGVhZF90aHJlYWRzPTEgc2xpY2VkX3RocmVhZHM9MCBucj0wIGRlY2ltYXRlPTEgaW50ZXJsYWNlZD0wIGJsdXJheV9jb21wYXQ9MCBjb25zdHJhaW5lZF9pbnRyYT0wIGJmcmFtZXM9MCB3ZWlnaHRwPTAga2V5aW50PTI1MCBrZXlpbnRfbWluPTEgc2NlbmVjdXQ9NDAgaW50cmFfcmVmcmVzaD0wIHJjX2xvb2thaGVhZD00MCByYz1jcmYgbWJ0cmVlPTEgY3JmPTIzLjAgcWNvbXA9MC42MCBxcG1pbj0wIHFwbWF4PTY5IHFwc3RlcD00IGlwX3JhdGlvPTEuNDAgYXE9MToxLjIwAIAAAAAPZYiEBfOf//8PRQABV5+AARggBwEYIAcBGCAHARggBwEYIAcBGCAHARggBwEYIAcAAAAHQZo4C+c6gAEYIAcBGCAHARggBwEYIAcBGCAHARggBwEYIAcBGCAHAAAAB0GaVAL5zqABGCAHARggBwEYIAcBGCAHARggBwEYIAcBGCAHARggBwAAAAZBmmAXznUBGCAHARggBwEYIAcBGCAHARggBwEYIAcBGCAHARggBwAAAAZBmoAXznUBGCAHARggBwEYIAcBGCAHARggBwEYIAcBGCAHARggBwAAAAZBmqAXznUBGCAHARggBwEYIAcBGCAHARggBwEYIAcBGCAHAAAABkGawBfOdQEYIAcBGCAHARggBwEYIAcBGCAHARggBwEYIAcBGCAHAAAABkGa4BfOdQEYIAcBGCAHARggBwEYIAcBGCAHARggBwEYIAcBGCAHAAAABkGbABfOdQEYIAcBGCAHARggBwEYIAcBGCAHARggBwEYIAcBGCAHAAAABkGbIBfOdQEYIAcBGCAHARggBwEYIAcBGCAHARggBwEYIAcBGCAH'], ['video/webm', 'GkXfo59ChoEBQveBAULygQRC84EIQoKEd2VibUKHgQJChYECGFOAZwEAAAAAABZOEU2bdLpNu4tTq4QVSalmU6yBoU27i1OrhBZUrmtTrIHYTbuMU6uEElTDZ1OsgguRTbuMU6uEHFO7a1OsghY47AEAAAAAAABZAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAVSalmsirXsYMPQkBNgI1MYXZmNjAuMTYuMTAwV0GNTGF2ZjYwLjE2LjEwMESJiEDDmAAAAAAAFlSua0qzrgEAAAAAAAA414EBc8WIoeS3rljMGh2cgQAitZyDdW5kiIEAhoVWX1ZQOIOBASPjg4Q7msoA4ImwgRC6gRCagQKuAQAAAAAACmnXgQJzxYiqvqnwDjtV+pyBACK1nIN1bmSIgQCGiEFfVk9SQklTg4EC4ZGfgQG1iEC/QAAAAAAAYmSBIGOiSioCHl0Bdm9yYmlzAAAAAAFAHwAAAAAAAIBXAAAAAAAAmQEDdm9yYmlzNAAAAFhpcGguT3JnIGxpYlZvcmJpcyBJIDIwMjAwNzA0IChSZWR1Y2luZyBFbnZpcm9ubWVudCkBAAAAFQAAAGVuY29kZXI9TGF2YzYwLjMxLjEwMgEFdm9yYmlzEkJDVgEAAAEADFIUISUZU0pjCJVSUikFHWNQW0cdY9Q5RiFkEFOISRmle08qlVhKyBFSWClFHVNMU0mVUpYpRR1jFFNIIVPWMWWhcxRLhkkJJWxNrnQWS+iZY5YxRh1jzlpKnWPWMUUdY1JSSaFzGDpmJWQUOkbF6GJ8MDqVokIovsfeUukthYpbir3XGlPrLYQYS2nBCGFz7bXV3EpqxRhjjDHGxeJTKILQkFUAAAEAAEAEAUJDVgEACgAAwlAMRVGA0JBVAEAGAIAAFEVxFMdxHEeSJMsCQkNWAQBAAAACAAAojuEokiNJkmRZlmVZlqZ5lqi5qi/7ri7rru3qug6EhqwEAMgAABiGIYfeScyQU5BJJilVzDkIofUOOeUUZNJSxphijFHOkFMMMQUxhtAphRDUTjmlDCIIQ0idZM4gSz3o4GLnOBAasiIAiAIAAIxBjCHGkHMMSgYhco5JyCBEzjkpnZRMSiittJZJCS2V1iLnnJROSialtBZSy6SU1kIrBQAABDgAAARYCIWGrAgAogAAEIOQUkgpxJRiTjGHlFKOKceQUsw5xZhyjDHoIFTMMcgchEgpxRhzTjnmIGQMKuYchAwyAQAAAQ4AAAEWQqEhKwKAOAEAgyRpmqVpomhpmih6pqiqoiiqquV5pumZpqp6oqmqpqq6rqmqrmx5nml6pqiqnimqqqmqrmuqquuKqmrLpqvatumqtuzKsm67sqzbnqrKtqm6sm6qrm27smzrrizbuuR5quqZput6pum6quvasuq6su2ZpuuKqivbpuvKsuvKtq3Ksq5rpum6oqvarqm6su3Krm27sqz7puvqturKuq7Ksu7btq77sq0Lu+i6tq7Krq6rsqzrsi3rtmzbQsnzVNUzTdf1TNN1Vde1bdV1bVszTdc1XVeWRdV1ZdWVdV11ZVv3TNN1TVeVZdNVZVmVZd12ZVeXRde1bVWWfV11ZV+Xbd33ZVnXfdN1dVuVZdtXZVn3ZV33hVm3fd1TVVs3XVfXTdfVfVvXfWG2bd8VfXVdnWhVWWdd/WfWWYdZ0wuq6uq7bs66os676u68Yw67owrLpt/K6tC8Or68ax676u3L6Patu+8Oq2Mby6bhy7sBu/7fvGsamqbZuuq+umK+u6bOu+b+u6cYyuq+uqLPu66sq+b+u68Ou+Lwyj6+q6Ksu6sNqyr8u6Lgy7rhvDatvC7tq6cMyyLgy37yvHrwtD1baF4dV1o6vbxm8Lw9I3dr4AAIABBwCAABPKQKEhKwKAOAEABiEIFWMQKsYghBBSCiGkVDEGIWMOSsYclBBKSSGU0irGIGSOScgckxBKaKmU0EoopaVQSkuhlNZSai2m1FoMobQUSmmtlNJaaim21FJsFWMQMuekZI5JKKW0VkppKXNMSsagpA5CKqWk0kpJrWXOScmgo9I5SKmk0lJJqbVQSmuhlNZKSrGl0kptrcUaSmktpNJaSam11FJtrbVaI8YgZIxByZyTUkpJqZTSWuaclA46KpmDkkopqZWSUqyYk9JBKCWDjEpJpbWSSiuhlNZKSrGFUlprrdWYUks1lJJaSanFUEprrbUaUys1hVBSC6W0FkpprbVWa2ottlBCa6GkFksqMbUWY22txRhKaa2kElspqcUWW42ttVhTSzWWkmJsrdXYSi051lprSi3W0lKMrbWYW0y5xVhrDSW0FkpprZTSWkqtxdZaraGU1koqsZWSWmyt1dhajDWU0mIpKbWQSmyttVhbbDWmlmJssdVYUosxxlhzS7XVlFqLrbVYSys1xhhrbjXlUgAAwIADAECACWWg0JCVAEAUAABgDGOMQWgUcsw5KY1SzjknJXMOQggpZc5BCCGlzjkIpbTUOQehlJRCKSmlFFsoJaXWWiwAAKDAAQAgwAZNicUBCg1ZCQBEAQAgxijFGITGIKUYg9AYoxRjECqlGHMOQqUUY85ByBhzzkEpGWPOQSclhBBCKaWEEEIopZQCAAAKHAAAAmzQlFgcoNCQFQFAFAAAYAxiDDGGIHRSOikRhExKJ6WREloLKWWWSoolxsxaia3E2EgJrYXWMmslxtJiRq3EWGIqAADswAEA7MBCKDRkJQCQBwBAGKMUY845ZxBizDkIITQIMeYchBAqxpxzDkIIFWPOOQchhM455yCEEELnnHMQQgihgxBCCKWU0kEIIYRSSukghBBCKaV0EEIIoZRSCgAAKnAAAAiwUWRzgpGgQkNWAgB5AACAMUo5JyWlRinGIKQUW6MUYxBSaq1iDEJKrcVYMQYhpdZi7CCk1FqMtXYQUmotxlpDSq3FWGvOIaXWYqw119RajLXm3HtqLcZac865AADcBQcAsAMbRTYnGAkqNGQlAJAHAEAgpBRjjDmHlGKMMeecQ0oxxphzzinGGHPOOecUY4w555xzjDHnnHPOOcaYc84555xzzjnnoIOQOeecc9BB6JxzzjkIIXTOOecchBAKAAAqcAAACLBRZHOCkaBCQ1YCAOEAAIAxlFJKKaWUUkqoo5RSSimllFICIaWUUkoppZRSSimllFJKKaWUUkoppZRSSimllFJKKaWUUkoppZRSSimllFJKKaWUUkoppZRSSimllFJKKaWUUkoppZRSSimllFJKKaWUUkoppZRSSimllFJKKaWUUkoppZRSSimllFJKKZVSSimllFJKKaWUUkoppQAg3woHAP8HG2dYSTorHA0uNGQlABAOAAAYwxiEjDknJaWGMQildE5KSSU1jEEopXMSUkopg9BaaqWk0lJKGYSUYgshlZRaCqW0VmspqbWUUigpxRpLSqml1jLnJKSSWkuttpg5B6Wk1lpqrcUQQkqxtdZSa7F1UlJJrbXWWm0tpJRaay3G1mJsJaWWWmupxdZaTKm1FltLLcbWYkutxdhiizHGGgsA4G5wAIBIsHGGlaSzwtHgQkNWAgAhAQAEMko555yDEEIIIVKKMeeggxBCCCFESjHmnIMQQgghhIwx5yCEEEIIoZSQMeYchBBCCCGEUjrnIIRQSgmllFJK5xyEEEIIpZRSSgkhhBBCKKWUUkopIYQQSimllFJKKSWEEEIopZRSSimlhBBCKKWUUkoppZQQQiillFJKKaWUEkIIoZRSSimllFJCCKWUUkoppZRSSighhFJKKaWUUkoJJZRSSimllFJKKSGUUkoppZRSSimlAACAAwcAgAAj6CSjyiJsNOHCAxAAAAACAAJMAIEBgoJRCAKEEQgAAAAAAAgA+AAASAqAiIho5gwOEBIUFhgaHB4gIiQAAAAAAAAAAAAAAAAEElTDZ0DYc3OgY8CAZ8iaRaOHRU5DT0RFUkSHjUxhdmY2MC4xNi4xMDBzc9ZjwItjxYih5LeuWMwaHWfIoUWjh0VOQ09ERVJEh5RMYXZjNjAuMzEuMTAyIGxpYnZweGfIoUWjiERVUkFUSU9ORIeTMDA6MDA6MTAuMDMyMDAwMDAwAHNz2WPAi2PFiKq+qfAOO1X6Z8ikRaOHRU5DT0RFUkSHl0xhdmM2MC4zMS4xMDIgbGlidm9yYmlzZ8ihRaOIRFVSQVRJT05Eh5MwMDowMDoxMC4wMzIwMDAwMDAAH0O2dUTY54EAo4WCAACAAKOjgQAggBACAJ0BKhAAEAAARwiFhYiZhIgCAgAMDWAA/v+rUICjhYIAIIAAo4WCAECAAKOFggBggACjhYIAgIAAo4WCAKCAAKOFggDAgACjhYIA4IAAo4WCAQCAAKOFggEggACjhYIBQIAAo4WCAWCAAKOFggGAgACjhYIBoIAAo4WCAcCAAKOFggHggACjhYICAIAAo4WCAiCAAKOFggJAgACjhYICYIAAo4WCAoCAAKOFggKggACjhYICwIAAo4WCAuCAAKOFggMAgACjhYIDIIAAo4WCA0CAAKOFggNggACjhYIDgIAAo4WCA6CAAKOFggPAgACjhYID4IAAo4WCBACAAKOZgQQIALEBAAEQEAAYADA/9AwAAAD+/6tQgKOFggQggACjhYIEQIAAo4WCBGCAAKOFggSAgACjhYIEoIAAo4WCBMCAAKOFggTggACjhYIFAIAAo4WCBSCAAKOFggVAgACjhYIFYIAAo4WCBYCAAKOFggWggACjhYIFwIAAo4WCBeCAAKOFggYAgACjhYIGIIAAo4WCBkCAAKOFggZggACjhYIGgIAAo4WCBqCAAKOFggbAgACjhYIG4IAAo4WCBwCAAKOFggcggACjhYIHQIAAo4WCB2CAAKOFggeAgACjhYIHoIAAo4WCB8CAAKOFggfggACjmYEH8ACxAQABEBAAGAAwP/QMAAAA/v+rUICjhYIIAIAAo4WCCCCAAKOFgghAgACjhYIIYIAAo4WCCICAAKOFggiggACjhYIIwIAAo4WCCOCAAKOFggkAgACjhYIJIIAAo4WCCUCAAKOFgglggACjhYIJgIAAo4WCCaCAAKOFggnAgACjhYIJ4IAAo4WCCgCAAKOFggoggACjhYIKQIAAo4WCCmCAAKOFggqAgACjhYIKoIAAo4WCCsCAAKOFggrggACjhYILAIAAo4WCCyCAAKOFggtAgACjhYILYIAAo4WCC4CAAKOFgguggACjhYILwIAAo5mBC9gAsQEAARAQABgAMD/0DAAAAP7/q1CAo4WCC+CAAKOFggwAgACjhYIMIIAAo4WCDECAAKOFggxggACjhYIMgIAAo4WCDKCAAKOFggzAgACjhYIM4IAAo4WCDQCAAKOFgg0ggACjhYINQIAAo4WCDWCAAKOFgg2AgACjhYINoIAAo4WCDcCAAKOFgg3ggACjhYIOAIAAo4WCDiCAAKOFgg5AgACjhYIOYIAAo4WCDoCAAKOFgg6ggACjhYIOwIAAo4WCDuCAAKOFgg8AgACjhYIPIIAAo4WCD0CAAKOFgg9ggACjhYIPgIAAo4WCD6CAAKOZgQ/AALEBAAEQEAAYADA/9AwAAAD+/6tQgKOFgg/AgACjhYIP4IAAo4WCEACAAKOFghAggACjhYIQQIAAo4WCEGCAAKOFghCAgACjhYIQoIAAo4WCEMCAAKOFghDggACjhYIRAIAAo4WCESCAAKOFghFAgACjhYIRYIAAo4WCEYCAAKOFghGggACjhYIRwIAAo4WCEeCAAKOFghIAgACjhYISIIAAo4WCEkCAAKOFghJggACjhYISgIAAo4WCEqCAAKOFghLAgACjhYIS4IAAo4WCEwCAAKOFghMggACjhYITQIAAo4WCE2CAAB9DtnVEzueCE4CjhYIAAIAAo4WCACCAAKOZgQAoALEBAAEQEAAYADA/9AwAAAD+/6tQgKOFggBAgACjhYIAYIAAo4WCAICAAKOFggCggACjhYIAwIAAo4WCAOCAAKOFggEAgACjhYIBIIAAo4WCAUCAAKOFggFggACjhYIBgIAAo4WCAaCAAKOFggHAgACjhYIB4IAAo4WCAgCAAKOFggIggACjhYICQIAAo4WCAmCAAKOFggKAgACjhYICoIAAo4WCAsCAAKOFggLggACjhYIDAIAAo4WCAyCAAKOFggNAgACjhYIDYIAAo4WCA4CAAKOFggOggACjhYIDwIAAo4WCA+CAAKOFggQAgACjmYEEEACxAQABEBAAGAAwP/QMAAAA/v+rUICjhYIEIIAAo4WCBECAAKOFggRggACjhYIEgIAAo4WCBKCAAKOFggTAgACjhYIE4IAAo4WCBQCAAKOFggUggACjhYIFQIAAo4WCBWCAAKOFggWAgACjhYIFoIAAo4WCBcCAAKOFggXggACjhYIGAIAAo4WCBiCAAKOFggZAgACjhYIGYIAAo4WCBoCAAKOFggaggACjhYIGwIAAo4WCBuCAAKOFggcAgACjhYIHIIAAo4WCB0CAAKOFggdggACjhYIHgIAAo4WCB6CAAKOFggfAgACjhYIH4IAAo5iBB/gAkQEAARAQFGAAwP/QMAAA/v+rUICjhYIIAIAAo4WCCCCAAKOFgghAgACjhYIIYIAAo4WCCICAAKOFggiggACjhYIIwIAAo4WCCOCAAKOFggkAgACjhYIJIIAAo4WCCUCAAKOFgglggACjhYIJgIAAo4WCCaCAAKOFggnAgACjhYIJ4IAAo4WCCgCAAKOFggoggACjhYIKQIAAo4WCCmCAAKOFggqAgACjhYIKoIAAo4WCCsCAAKOFggrggACjhYILAIAAo4WCCyCAAKOFggtAgACjhYILYIAAo4WCC4CAAKOFgguggACjhYILwIAAo5mBC+AAsQEAARAQABgAMD/0DAAAAP7/q1CAo4WCC+CAAKOFggwAgACjhYIMIIAAo4WCDECAAKOFggxggACjhYIMgIAAo4WCDKCAAKOFggzAgACjhYIM4IAAo4WCDQCAAKOFgg0ggACjhYINQIAAo4WCDWCAAKOFgg2AgACjhYINoIAAo4WCDcCAAKOFgg3ggACjhYIOAIAAo4WCDiCAAKOFgg5AgACjhYIOYIAAo4WCDoCAAKOFgg6ggACjhYIOwIAAo4WCDuCAAKOFgg8AgACjhYIPIIAAo4WCD0CAAKOFgg9ggACjhYIPgIAAo4WCD6CAAKOFgg/AgACjmYEPyACxAQABEBAAGAAwP/QMAAAA/v+rUICjhYIP4IAAo4WCEACAAKOFghAggACjhYIQQIAAo4WCEGCAAKOFghCAgACjhYIQoIAAo4WCEMCAAKOFghDggACjhYIRAIAAo4WCESCAAKOFghFAgACjhYIRYIAAo4WCEYCAAKOFghGggACjhYIRwIAAo4WCEeCAAKOFghIAgACjhYISIIAAo4WCEkCAAKOFghJggACjhYISgIAAo4WCEqCAAKOFghLAgACjhYIS4IAAo4WCEwCAAKOFghMggACjhYITQIAAo4WCE2CAAB9DtnWS54InAKOFggAAgACjhYIAIIAAHFO7a5G7j7OBILeK94EB8YIMb/CBCg==']]) { const so = document.createElement('source'); so.type = t; so.src = 'data:' + t + ';base64,' + d; awake.appendChild(so); }
document.body.appendChild(awake);
function keepAwake() {
  if ('wakeLock' in navigator && window.isSecureContext) {
    if (!lock) navigator.wakeLock.request('screen').then((l) => { lock = l; l.addEventListener('release', () => { lock = null; }); }).catch(() => {});
    return;
  }
  const r = awake.play(); if (r && r.catch) r.catch(() => {});
}
// Coming back to the page (after the phone locked, or a swipe away): the
// screen's on again, so get back in with one tap, full screen and sideways
function welcomeBack() {
  if (document.visibilityState !== 'visible') return;
  keepAwake();
  const full = standalone || isIOS || !canFs || document.fullscreenElement || document.webkitFullscreenElement;
  if (!full && $('gate').dataset.done) { $('gate').classList.add('back'); $('gate').style.display = 'flex'; }
}
document.addEventListener('visibilitychange', welcomeBack);
document.addEventListener('fullscreenchange', () => { if (!(document.fullscreenElement || document.webkitFullscreenElement)) setTimeout(welcomeBack, 300); });
// Any touch at all re-arms it (a phone may stop a video it decides is idle)
document.addEventListener('pointerdown', keepAwake, {passive: true});
$('gate').addEventListener('pointerdown', () => { $('gate').style.display = 'none'; $('gate').dataset.done = '1'; goFull(); keepAwake(); setTimeout(fsShow, 400); });
if (location.search.includes('nogate')) { $('gate').style.display = 'none'; $('gate').dataset.done = '1'; }
// ---------------------------------------------------------------- no zooming (iPhone)
// Safari on iOS ignores "user-scalable=no", so two thumbs on the screen at
// once (the stick and a button) read as a pinch, and a quick double press
// as a double-tap zoom: either zooms the controller off the edge. Block
// both, and if the page ever does end up zoomed, snap it back.
const vpMeta = document.querySelector('meta[name=viewport]');
for (const ev of ['gesturestart', 'gesturechange', 'gestureend']) document.addEventListener(ev, (e) => e.preventDefault(), {passive: false});
document.addEventListener('dblclick', (e) => e.preventDefault(), {passive: false});
let lastTouchEnd = 0;
document.addEventListener('touchend', (e) => { const now = Date.now(); if (now - lastTouchEnd < 350 && e.cancelable) e.preventDefault(); lastTouchEnd = now; }, {passive: false});
document.addEventListener('touchmove', (e) => { if ((e.scale !== undefined && e.scale !== 1) && e.cancelable) e.preventDefault(); }, {passive: false});
let zoomedAt = 0;
function unzoom() {
  const vv = window.visualViewport;
  if (!vv || vv.scale <= 1.01) { zoomedAt = 0; return; }
  // Still stuck after a few tries: reload. The page keeps its player token,
  // so it rejoins as the same player on the same chibi.
  if (!zoomedAt) zoomedAt = Date.now();
  else if (Date.now() - zoomedAt > 2500) { zoomedAt = 0; location.reload(); return; }
  // (re-setting the viewport tag makes Safari drop back to 1x)
  const c = vpMeta.getAttribute('content');
  vpMeta.setAttribute('content', c.replace('maximum-scale=1', 'maximum-scale=1.01'));
  setTimeout(() => { vpMeta.setAttribute('content', c); window.scrollTo(0, 0); }, 50);
}
if (window.visualViewport) { visualViewport.addEventListener('resize', unzoom); visualViewport.addEventListener('scroll', unzoom); }
setInterval(unzoom, 1000);
// ---------------------------------------------------------------- the wallet and the ute shop
let wal = {cash: 0, pour: 0, banked: 0, utes: [], ute: '', kit: [], name: ''}, shop = {utes: [], kit: []};
let walletOpen = false, wTab = 'garage', wPick = '', uteSvgShown = false;
// The turning ute: the game draws it once all the way round and sends the set
// ('U key n', then 'u i jpeg' per angle); the phone spins through it here, blending
// each angle into the next (streaming a picture at a time lagged on most phones).
// Sets stay for the session, so going back to one costs nothing.
const UTE_TURN = 0.55, UTE_KEEP = 24;
const uteSets = new Map();
let uteCur = '', uteAsk = 0, uteSpin = 0;
function uteSet() { return uteSets.get(uteCur); }
function uteHas() { const st = uteSet(); return !!st && st.got > 0; }
function onUteSet(m) {
  const key = m[1], n = parseInt(m[2]) || 36;
  uteCur = key;
  if (!uteSets.has(key)) {
    uteSets.set(key, {n: n, got: 0, imgs: new Array(n), urls: new Array(n)});
    while (uteSets.size > UTE_KEEP) {
      const old = uteSets.keys().next().value;
      if (old === key) break;
      for (const u of uteSets.get(old).urls) if (u) URL.revokeObjectURL(u);
      uteSets.delete(old);
    }
  }
  // (told to show one it no longer has, and nothing coming: ask for it again)
  clearTimeout(uteAsk);
  uteAsk = setTimeout(() => { const st = uteSets.get(key); if (uteCur === key && st && st.got === 0) send('uneed ' + key); }, 1500);
  if (walletOpen) { if (uteHas() !== !uteSvgShown) drawWallet(); }
  uteStartSpin();
}
function onUteFrame(d) {
  const sp = d.indexOf(' ', 2), i = parseInt(d.slice(2, sp)), st = uteSet();
  if (!st || !(i >= 0 && i < st.n) || st.imgs[i]) return;
  const bin = atob(d.slice(sp + 1)), a = new Uint8Array(bin.length);
  for (let k = 0; k < bin.length; k++) a[k] = bin.charCodeAt(k);
  const url = URL.createObjectURL(new Blob([a], {type: 'image/jpeg'}));
  const im = new Image();
  im.onload = () => { st.got++; if (walletOpen && uteSvgShown && st === uteSet()) drawWallet(); };
  im.src = url;
  st.imgs[i] = im; st.urls[i] = url;
}
// (the nearest angle that's arrived, while the set's still coming in)
function uteNear(st, i) {
  for (let k = 0; k < st.n; k++) {
    const a = st.imgs[(i - k + st.n) % st.n];
    if (a && a.complete && a.naturalWidth) return a;
  }
  return null;
}
let uteLast = 0;
function uteDraw(t) {
  uteSpin = 0;
  if (!walletOpen) return;
  uteSpin = requestAnimationFrame(uteDraw);
  if (t - uteLast < 33) return;
  uteLast = t;
  const st = uteSet();
  if (!st || !st.got) return;
  const pos = ((t / 1000) * UTE_TURN / (2 * Math.PI) * st.n) % st.n;
  const i0 = Math.floor(pos), f = pos - i0;
  const a = uteNear(st, i0), b = st.imgs[(i0 + 1) % st.n];
  for (const cv of document.querySelectorAll('#wallet canvas.uteimg')) {
    const g = cv.getContext('2d');
    if (a) { g.globalAlpha = 1; g.drawImage(a, 0, 0, cv.width, cv.height); }
    if (b && b.complete && b.naturalWidth && f > 0.02) { g.globalAlpha = f; g.drawImage(b, 0, 0, cv.width, cv.height); }
  }
}
function uteStartSpin() { if (walletOpen && !uteSpin) uteSpin = requestAnimationFrame(uteDraw); }
// The turning ute or, until its set comes, the side view
function uteInner() {
  const kit = (wTab === 'utes' && wPick) ? (wal.utes.includes(wPick) && wPick === wal.ute ? wal.kit : []) : wal.kit;
  const ute = (wTab === 'utes' && wPick) ? wPick : (wal.ute || 'hilux');
  uteSvgShown = !uteHas();
  return uteHas() ? '<canvas class="uteimg" width="400" height="250"></canvas>' : uteSvg(ute, kit);
}
function uteView(tag) {
  return '<div class="uteview"><div class="vimg">' + uteInner() + '</div><div class="tag hd">' + esc(tag) + '</div></div>';
}
// (the shop's view stays put, so a stamp or flash plays on through a redraw)
function shopView(tag) {
  const v = $('wview');
  const im = v.querySelector('.uteimg');
  if (!(uteHas() && im)) v.querySelector('.vimg').innerHTML = uteInner();
  v.querySelector('.tag').textContent = tag;
}
function sendPreview() { send('preview ' + wTab + ' ' + (wPick || '-')); }
const money = (n) => (n < 0 ? '-$' : '$') + Math.abs(n).toLocaleString('en-AU');
function onWallet(j) {
  const more = j.cash > wal.cash;
  wal = j;
  $('wbal').textContent = money(j.cash);
  if (more) { const b = $('walletbtn'); b.classList.remove('bump'); void b.offsetWidth; b.classList.add('bump'); }
  if (walletOpen) drawWallet();
}
function openWallet() { walletOpen = true; wPick = ''; uteCur = ''; endStick(); closeSwap(); $('wallet').classList.add('on'); send('wallet 1'); sendPreview(); drawWallet(); uteStartSpin(); buzz(BUZZ.press); }
function closeWallet() { walletOpen = false; $('wallet').classList.remove('on'); send('wallet 0'); }
$('walletbtn').addEventListener('pointerdown', (e) => { e.preventDefault(); walletOpen ? closeWallet() : openWallet(); });
$('wx').addEventListener('pointerdown', (e) => { e.preventDefault(); closeWallet(); });
document.querySelectorAll('#wallet .tabs button[data-tab]').forEach(b => b.addEventListener('pointerdown', (e) => { e.preventDefault(); wTab = b.dataset.tab; wPick = ''; $('wbody').scrollTop = 0; sendPreview(); drawWallet(); buzz(BUZZ.press); }));
// A side-on ute, with the kit that's fitted
function uteSvg(id, kit) {
  const u = shop.utes.find(x => x.id === id) || {col: 'cfcfcf'}, has = (k) => kit.includes(k);
  const lift = has('lift') ? 7 : 0, r = has('mudtyres') ? 21 : 17, gy = 124, d = -lift - (r - 17);
  const col = '#' + u.col, dark = '#2a2d33';
  let s = '<svg viewBox="0 0 300 130">';
  s += '<path d="M0 ' + (gy + 1) + ' h300" stroke="#3a3d47" stroke-width="2"/>';
  const wheel = (x) => '<circle cx="' + x + '" cy="' + (gy - r) + '" r="' + r + '" fill="#16171a"/>' + (has('mudtyres') ? '<circle cx="' + x + '" cy="' + (gy - r) + '" r="' + r + '" fill="none" stroke="#3b3d42" stroke-width="5" stroke-dasharray="3 3"/>' : '') + '<circle cx="' + x + '" cy="' + (gy - r) + '" r="' + (r * 0.5) + '" fill="#8b9097"/>';
  s += '<g transform="translate(0 ' + d + ')">';
  if (has('canopy')) s += '<rect x="190" y="38" width="88" height="30" rx="3" fill="#c9ced3" stroke="#8b9097"/><rect x="198" y="44" width="72" height="14" rx="2" fill="#3c4a57"/>';
  else {
    if (has('drawers')) s += '<rect x="196" y="58" width="78" height="9" fill="#555b62"/>';
    const lift2 = has('drawers') ? 9 : 0;
    if (has('fridge')) s += '<rect x="198" y="' + (52 - lift2) + '" width="24" height="16" rx="2" fill="#5d7f9e"/>';
    if (has('jerrycans')) s += '<rect x="226" y="' + (54 - lift2) + '" width="10" height="14" rx="1" fill="#c8372d"/><rect x="238" y="' + (54 - lift2) + '" width="10" height="14" rx="1" fill="#3c7a3a"/>';
    if (has('swag')) s += '<rect x="250" y="' + (58 - lift2) + '" width="26" height="10" rx="5" fill="#5f6b3a"/>';
  }
  s += '<path d="M22 96 L24 75 Q26 68 40 67 L106 64 L128 40 L188 40 L192 66 L280 66 L282 96 Z" fill="' + col + '" stroke="#1b1c20" stroke-width="2"/>';
  s += '<path d="M113 64 L131 45 L156 45 L156 64 Z M160 64 L160 45 L183 45 L186 64 Z" fill="#2f3a44"/>';
  s += '<path d="M22 86 h260" stroke="rgba(0,0,0,.18)" stroke-width="3"/>';
  if (has('bullbar')) s += '<path d="M10 98 V64 H26 M10 72 H26 M10 82 H26 M18 64 V98" fill="none" stroke="#2a2d33" stroke-width="4" stroke-linejoin="round"/>';
  if (has('winch')) s += '<rect x="11" y="86" width="13" height="8" rx="2" fill="#111"/>';
  if (has('spotlights')) s += '<circle cx="14" cy="58" r="6" fill="#ffe680" stroke="#222" stroke-width="2"/>';
  if (has('snorkel')) s += '<path d="M102 70 L108 38 L118 30" fill="none" stroke="#111" stroke-width="5" stroke-linecap="round"/>';
  if (has('roofrack')) s += '<rect x="124" y="33" width="68" height="4" fill="' + dark + '"/><path d="M130 37 v3 M186 37 v3" stroke="' + dark + '" stroke-width="3"/>';
  if (has('rooftent')) s += '<rect x="120" y="18" width="76" height="15" rx="3" fill="#5f6b3a" stroke="#3e4626"/>';
  if (has('awning')) s += '<rect x="124" y="37" width="66" height="4" rx="2" fill="#2f3a2a"/>';
  if (has('lightbar')) s += '<rect x="130" y="' + (has('roofrack') ? 29 : 35) + '" width="50" height="4" rx="2" fill="#fff7c2" stroke="#222"/>';
  s += '</g>' + wheel(72) + wheel(232) + '</svg>';
  return s;
}
function drawWallet() {
  $('wwho').textContent = (wal.name || 'YOUR').toUpperCase() + "'S WALLET";
  $('wcash').textContent = money(wal.cash);
  $('wpour').textContent = wal.pour ? 'This pour: ' + (wal.pour > 0 ? '+' : '') + money(wal.pour) : 'Every job you do pays in here.';
  $('wbanked').textContent = 'Earned all up: ' + money(wal.banked);
  $('wpurse').innerHTML = wal.purse || '';
  document.querySelectorAll('#wallet .tabs button[data-tab]').forEach(b => b.classList.toggle('on', b.dataset.tab === wTab));
  $('wallet').classList.toggle('shop', wTab !== 'garage');
  const body = $('wbody');
  let note = '', can = false;
  if (wTab === 'garage') {
    if (!wal.ute) body.innerHTML = '<div class="garage"><div class="n hd">No ute yet</div><div class="kitl">Save up and pick one from the Utes tab. A Hilux is ' + money((shop.utes[0] || {price: 0}).price) + '.</div></div>';
    else {
      const u = shop.utes.find(x => x.id === wal.ute) || {name: wal.ute};
      const names = wal.kit.map(k => (shop.kit.find(x => x.id === k) || {name: k}).name);
      body.innerHTML = '<div class="garage">' + uteView('') + '<div class="n hd">' + esc(u.name) + '</div><div class="kitl">' + (names.length ? esc(names.join(' · ')) : 'Stock standard. Kit it out from the 4x4 and Camping tabs.') + '</div></div>';
    }
    note = 'Your ute is yours to drive when the crew knocks off.';
  } else {
    const list = wTab === 'utes' ? shop.utes : shop.kit.filter(k => k.shop === wTab);
    body.innerHTML = '<div class="items">' + list.map(it => {
      const owned = wTab === 'utes' ? wal.utes.includes(it.id) : wal.kit.includes(it.id);
      const short = !owned && wal.cash < it.price;
      const cls = 'it' + (it.id === wPick ? ' pick' : '') + (owned ? ' have' : '') + (owned && wTab === 'utes' ? ' drive' : '') + (short ? ' short' : '');
      const pr = owned ? (wTab === 'utes' ? (wal.ute === it.id ? 'Driving it' : 'Yours: tap to drive') : 'Fitted') : money(it.price) + (short ? ' · ' + money(it.price - wal.cash) + ' short' : '');
      return '<button class="' + cls + '" data-id="' + it.id + '"><span class="n hd">' + esc(it.name) + '</span><span class="l">' + esc(it.line || 'Ute') + '</span><span class="pr hd">' + pr + '</span></button>';
    }).join('') + '</div>';
    const it = list.find(x => x.id === wPick);
    const kitOn = wTab !== 'utes' && it && !wal.kit.includes(it.id);
    shopView(kitOn ? 'Preview: ' + it.name : (wTab === 'utes' && it ? it.name : ''));
    if (!it) note = wTab === 'utes' ? 'Pick a ute. You drive the one you picked last.' : (wal.ute ? 'Pick some kit for your ute.' : 'Buy a ute first, then kit it out.');
    else {
      const owned = wTab === 'utes' ? wal.utes.includes(it.id) : wal.kit.includes(it.id);
      const need = it.needs && !wal.kit.includes(it.needs) ? (shop.kit.find(x => x.id === it.needs) || {}).name : '';
      if (owned && wTab === 'utes') { note = 'Hold to drive the ' + it.name + '.'; can = wal.ute !== it.id; }
      else if (owned) note = 'Already on the ute.';
      else if (wTab !== 'utes' && !wal.ute) note = 'Buy a ute first.';
      else if (need) note = 'Needs the ' + need.toLowerCase() + ' first.';
      else if (wal.cash < it.price) note = money(it.price - wal.cash) + ' to go. Keep pouring.';
      else { note = it.name + ' for ' + money(it.price) + '. Leaves ' + money(wal.cash - it.price) + '.'; can = true; }
    }
  }
  $('wnote').textContent = note;
  $('wbuy').disabled = !can;
  $('wbuy').style.display = wTab === 'garage' ? 'none' : '';
  const drive = wTab === 'utes' && wal.utes.includes(wPick);
  $('wbuy').querySelector('span').textContent = drive ? 'HOLD TO DRIVE' : 'HOLD TO BUY';
}
// (a tap picks; a drag scrolls the list without picking)
$('wbody').addEventListener('click', (e) => { const b = e.target.closest('button.it'); if (!b) return; wPick = b.dataset.id; sendPreview(); drawWallet(); buzz(BUZZ.press); });
holdButton($('wbuy'), 700, () => { if (wPick) send('buy ' + wPick); });
// Bought: the part goes on the turning ute (the game drops it in with sparks)
// and the phone stamps it INSTALLED
function onBought(j) {
  if (j.why) { toast(j.why); return; }
  buzz([20, 40, 20, 40, 60]);
  stars($('wcash'), 20);
  const isUte = shop.utes.some(u => u.id === j.id);
  wPick = isUte ? j.id : '';
  setTimeout(() => {
    drawWallet();
    const v = document.querySelector('#wview .uteview');
    const st = v.querySelector('.stamp'), fl = v.querySelector('.flash');
    st.textContent = isUte ? "IT'S YOURS" : 'INSTALLED';
    for (const el of [st, fl]) { el.classList.remove('go'); void el.offsetWidth; el.classList.add('go'); }
    stars(v, 26);
  }, 120);
}
function showWalletBtn() { $('walletbtn').classList.toggle('on', screen === 'play' || screen === 'pause'); if (walletOpen && screen !== 'play' && screen !== 'pause') closeWallet(); if (screen === 'sign' && walletOpen) closeWallet(); }
connect();
</script>
</body>
</html>
"""
