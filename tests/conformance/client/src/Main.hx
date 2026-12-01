package;

import air.net.WebSocket;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.utils.ByteArray;
import openfl.Vector;

/**
	One scenario: the URL the client connects to, and what it does before and once connected.
**/
typedef Scenario =
{
	name:String,
	?url:String,
	?protocols:Array<String>,
	?beforeConnect:WebSocket->Void,
	?afterConnectCall:WebSocket->Void,
	?onConnect:WebSocket->Void,
	?acceptCertificate:Bool,
	?duration:Int,
	/** Why AIR itself crashes on this scenario: it is skipped there, and played on the other targets. */
	?crashesAir:String
}

/**
	The client side of the conformance scenarios for air.net.WebSocket.

	The same source runs in AIR, where air.net.WebSocket is the runtime's, and on Lime's targets
	with air-compat. Each scenario connects to the conformance server, acts, and logs every event
	and every exception as one line, `CLI|scenario|...`, so the transcripts of the two can be
	compared line by line. The server's host is the first argument, or in AIR the content of host.txt beside the SWF (127.0.0.1 by default).
**/
class Main extends Sprite
{
	static inline var PLAIN_PORT = 8765;
	static inline var TLS_PORT = 8766;

	var host = "127.0.0.1";
	var scenarios:Array<Scenario>;
	var index = 0;
	var sockets:Array<WebSocket> = [];

	public function new()
	{
		super();

		#if air
		// The invoke event, which carries adl's arguments, has gone by the time OpenFL makes Main
		var file = flash.filesystem.File.applicationDirectory.resolvePath("host.txt");
		if (file.exists)
		{
			var stream = new flash.filesystem.FileStream();
			stream.open(file, flash.filesystem.FileMode.READ);
			host = StringTools.trim(stream.readUTFBytes(stream.bytesAvailable));
			stream.close();
		}
		haxe.Timer.delay(start, 100);
		#elseif js
		// In a browser, the page's query: index.html?host=...
		var query = ~/[?&]host=([^&]+)/;
		if (query.match(js.Browser.location.search)) host = StringTools.urlDecode(query.matched(1));
		haxe.Timer.delay(start, 100);
		#else
		var args = Sys.args();
		if (args.length > 0) host = args[0];
		haxe.Timer.delay(start, 100);
		#end
	}

	function start():Void
	{
		// An error the runtime itself throws, from its own event handler, is logged rather than shown:
		// in a debug AIR, it opens a dialog that stops the run
		#if flash
		flash.Lib.current.loaderInfo.uncaughtErrorEvents.addEventListener(flash.events.UncaughtErrorEvent.UNCAUGHT_ERROR, function(e:flash.events.UncaughtErrorEvent)
		{
			e.preventDefault();
			line(index > 0 ? scenarios[index - 1].name : "RUN", "uncaught " + describeError(e.error));
		});
		#end

		scenarios = makeScenarios();
		line("RUN", "host=" + host + " scenarios=" + scenarios.length);
		next();
	}

	function next():Void
	{
		if (index >= scenarios.length)
		{
			line("RUN", "done");
			haxe.Timer.delay(quit, 300);
			return;
		}

		var scenario = scenarios[index++];
		run(scenario);
		haxe.Timer.delay(function()
		{
			line(scenario.name, "end");
			next();
		}, scenario.duration != null ? scenario.duration : 2500);
	}

	function run(s:Scenario):Void
	{
		line(s.name, "begin");

		#if air
		if (s.crashesAir != null)
		{
			line(s.name, "skipped in AIR, which crashes: " + s.crashesAir);
			return;
		}
		#end

		var ws = new WebSocket();
		sockets.push(ws);
		var name = s.name;

		ws.addEventListener("connect", function(e:Event)
		{
			logEvent(name, ws, e);
			if (s.onConnect != null) guard(name, "onConnect", function() s.onConnect(ws));
		});
		ws.addEventListener("websocketData", function(e:Event) logEvent(name, ws, e));
		ws.addEventListener("close", function(e:Event) logEvent(name, ws, e));
		ws.addEventListener("ioError", function(e:Event) logEvent(name, ws, e));
		ws.addEventListener("securityError", function(e:Event) logEvent(name, ws, e));
		ws.addEventListener("certificateError", function(e:Event)
		{
			logEvent(name, ws, e);
			if (s.acceptCertificate == true)
			{
				e.preventDefault();
				line(name, "preventDefault");
			}
		});

		if (s.beforeConnect != null) guard(name, "beforeConnect", function() s.beforeConnect(ws));

		var url = s.url != null ? s.url : "ws://" + host + ":" + PLAIN_PORT + "/" + name;
		url = StringTools.replace(url, "HOST", host);

		guard(name, "connect", function()
		{
			if (s.protocols != null)
			{
				ws.connect(url, Vector.ofArray(s.protocols));
			}
			else
			{
				ws.connect(url);
			}
		});

		if (s.afterConnectCall != null) guard(name, "afterConnectCall", function() s.afterConnectCall(ws));
	}

	function makeScenarios():Array<Scenario>
	{
		var list:Array<Scenario> = [];
		function add(s:Scenario) list.push(s);

		// Messages both ways
		add({name: "echo", onConnect: function(ws)
		{
			send(ws, "echo", WebSocket.fmtTEXT, "hello");
			send(ws, "echo", WebSocket.fmtBINARY, bytes([0, 1, 2, 254, 255]));
		}});
		add({name: "send-types", onConnect: function(ws)
		{
			send(ws, "send-types", WebSocket.fmtTEXT, "text from a String");
			send(ws, "send-types", WebSocket.fmtTEXT, textBytes("text from a ByteArray"));
			send(ws, "send-types", WebSocket.fmtBINARY, textBytes("binary from a ByteArray"));
			send(ws, "send-types", WebSocket.fmtBINARY, "binary from a String");
			send(ws, "send-types", WebSocket.fmtTEXT, "");
			send(ws, "send-types", WebSocket.fmtTEXT, null);
			send(ws, "send-types", WebSocket.fmtTEXT, 42);
			send(ws, "send-types", 3, "reserved opcode");
		}});
		add({name: "sizes", onConnect: function(ws)
		{
			for (n in [125, 126, 65535, 65536])
				send(ws, "sizes", WebSocket.fmtTEXT, repeat("a", n));
		}});
		add({name: "big", onConnect: function(ws)
		{
			var b = new ByteArray();
			for (i in 0...(1 << 20))
				b.writeByte(i % 251);
			send(ws, "big", WebSocket.fmtBINARY, b);
		}, duration: 5000});
		add({name: "server-text"});
		add({name: "server-text-empty"});
		add({name: "server-binary"});
		add({name: "server-sizes", duration: 3500});
		add({name: "server-fragmented"});
		add({name: "server-bad-utf8"});

		// Control frames
		add({name: "server-ping"});
		add({name: "server-pong"});
		add({name: "server-ping-too-long"});
		add({name: "client-ping", onConnect: function(ws)
		{
			send(ws, "client-ping", WebSocket.fmtPING, "xyz");
			send(ws, "client-ping", WebSocket.fmtPING, null);
		}});
		add({name: "client-pong", onConnect: function(ws)
		{
			send(ws, "client-pong", WebSocket.fmtPONG, "unsolicited");
		}});
		add({name: "client-close-frame", url: "ws://HOST:" + PLAIN_PORT + "/client-close", onConnect: function(ws)
		{
			send(ws, "client-close-frame", WebSocket.fmtCLOSE, null);
		}});

		// Closing
		add({name: "client-close", onConnect: function(ws)
		{
			call("client-close", "close()", function() ws.close());
			haxe.Timer.delay(function() call("client-close", "close() again", function() ws.close()), 500);
			haxe.Timer.delay(function() send(ws, "client-close", WebSocket.fmtTEXT, "after close"), 600);
		}});
		add({name: "client-close-code", onConnect: function(ws)
		{
			call("client-close-code", "close(3000)", function() ws.close(3000));
		}});
		add({name: "client-close-bad-code", url: "ws://HOST:" + PLAIN_PORT + "/client-close-code", onConnect: function(ws)
		{
			call("client-close-bad-code", "close(999)", function() ws.close(999));
		}});
		add({name: "server-close"});
		add({name: "server-close-empty"});
		add({name: "server-drop"});
		add({name: "server-drop-mid-message"});
		add({name: "send-before-connect", afterConnectCall: function(ws)
		{
			send(ws, "send-before-connect", WebSocket.fmtTEXT, "too early");
		}});
		add({name: "close-before-connect", afterConnectCall: function(ws)
		{
			call("close-before-connect", "close()", function() ws.close());
		}});
		add({name: "close-unconnected", crashesAir: "close() on a WebSocket never connected (access violation in Adobe AIR.dll, AIR 51.4.1)", beforeConnect: function(ws)
		{
			call("close-unconnected", "close()", function() ws.close());
			send(ws, "close-unconnected", WebSocket.fmtTEXT, "never connected");
		}});
		add({name: "connect-twice", url: "ws://HOST:" + PLAIN_PORT + "/echo", onConnect: function(ws)
		{
			call("connect-twice", "connect() again", function() ws.connect("ws://" + host + ":" + PLAIN_PORT + "/echo"));
		}});

		// Handshake
		add({name: "subprotocol", protocols: ["chat.v2", "chat.v1"]});
		add({name: "subprotocol-none", protocols: ["chat.v1"]});
		add({name: "subprotocol-unoffered", protocols: ["chat.v1"]});
		add({name: "protocol-setter", url: "ws://HOST:" + PLAIN_PORT + "/subprotocol-none", beforeConnect: function(ws)
		{
			call("protocol-setter", "protocol = chat.v3", function() ws.protocol = "chat.v3");
		}});
		add({name: "reject-400"});
		add({name: "reject-no-upgrade"});
		add({name: "reject-bad-accept"});
		add({name: "query", url: "ws://HOST:" + PLAIN_PORT + "/echo?x=1&y=two#fragment"});
		add({name: "no-path", url: "ws://HOST:" + PLAIN_PORT});

		// Bad frames from the server
		add({name: "server-masked"});
		add({name: "server-bad-opcode"});
		add({name: "server-rsv"});

		// Connection failures and bad URLs
		add({name: "refused", url: "ws://HOST:8769/refused"});
		add({name: "dns", url: "ws://nonexistent.invalid:" + PLAIN_PORT + "/dns", duration: 8000});
		add({name: "bad-url-http", url: "http://HOST:" + PLAIN_PORT + "/echo"});
		add({name: "bad-url-garbage", url: "not a url"});
		add({name: "bad-url-no-host", url: "ws://"});
		add({name: "bad-url-port", url: "ws://HOST:99999/echo"});

		// TLS
		add({name: "tls-reject", url: "wss://HOST:" + TLS_PORT + "/tls-reject", duration: 4000});
		add({name: "tls-accept", url: "wss://HOST:" + TLS_PORT + "/tls-accept", acceptCertificate: true, onConnect: function(ws)
		{
			send(ws, "tls-accept", WebSocket.fmtTEXT, "over tls");
		}, duration: 4000});

		return list;
	}

	function send(ws:WebSocket, name:String, opcode:UInt, data:Dynamic):Void
	{
		call(name, "sendMessage(" + opcode + ", " + describeValue(data) + ")", function() ws.sendMessage(opcode, data));
	}

	function call(name:String, what:String, f:Void->Void):Void
	{
		line(name, "call " + what);
		guard(name, what, f);
	}

	function guard(name:String, what:String, f:Void->Void):Void
	{
		try
		{
			f();
		}
		catch (e:Dynamic)
		{
			line(name, "throw in " + what + ": " + describeError(e));
		}
	}

	function logEvent(name:String, ws:WebSocket, e:Event):Void
	{
		var d:Dynamic = e;
		var parts = ["event " + e.type, "class=" + shortClass(e), "bubbles=" + e.bubbles, "cancelable=" + e.cancelable];

		// Through Reflect.getProperty: outside Flash, a property read on a Dynamic skips its getter
		if (e.type == "websocketData")
		{
			parts.push("format=" + Reflect.getProperty(d, "format"));
			var data:ByteArray = Reflect.getProperty(d, "data");
			parts.push("data=" + describeBytes(data));
			parts.push("position=" + data.position);
			var text:Dynamic = Reflect.getProperty(d, "stringData");
			parts.push("stringData=" + (text == null ? "null" : quote(text)));
		}

		if (e.type == "ioError" || e.type == "securityError" || e.type == "certificateError")
		{
			parts.push("text=" + quote(Std.string(Reflect.getProperty(d, "text"))));
			parts.push("errorID=" + Std.string(Reflect.getProperty(d, "errorID")));
		}

		parts.push("closeReason=" + safe(function() return ws.closeReason));
		parts.push("protocol=" + safe(function() return ws.protocol));
		line(name, parts.join(" "));
	}

	function safe(f:Void->Dynamic):String
	{
		try
		{
			var v = f();
			return v == null ? "null" : quote(Std.string(v));
		}
		catch (e:Dynamic)
		{
			return "throws(" + describeError(e) + ")";
		}
	}

	static function describeError(e:Dynamic):String
	{
		#if flash
		if (Std.isOfType(e, flash.errors.Error))
		{
			var err:flash.errors.Error = e;
			return shortClass(e) + " errorID=" + err.errorID + " message=" + quote(err.message);
		}
		#else
		if (Std.isOfType(e, openfl.errors.Error))
		{
			var err:openfl.errors.Error = e;
			return shortClass(e) + " errorID=" + err.errorID + " message=" + quote(err.message);
		}
		#end
		return shortClass(e) + " " + quote(Std.string(e));
	}

	static function describeValue(v:Dynamic):String
	{
		if (v == null) return "null";
		if (Std.isOfType(v, String))
		{
			var s:String = v;
			return s.length > 30 ? "String(len=" + s.length + ")" : quote(s);
		}
		if (Std.isOfType(v, ByteArrayData)) return "ByteArray(len=" + (v : ByteArray).length + ")";
		if (Std.isOfType(v, Float)) return "Number(" + Std.string(v) + ")";
		return shortClass(v) + "(" + Std.string(v) + ")";
	}

	static function describeBytes(b:ByteArray):String
	{
		if (b == null) return "null";
		var position = b.position;
		var hex = new StringBuf();
		var adler = 1, sum = 0;
		for (i in 0...b.length)
		{
			var v = b[i];
			if (i < 24) hex.add(StringTools.hex(v, 2).toLowerCase());
			adler = (adler + v) % 65521;
			sum = (sum + adler) % 65521;
		}
		b.position = position;
		return "len=" + b.length + " hex=" + hex.toString() + (b.length > 24 ? "…" : "") + " adler=" + StringTools.hex((sum << 16) | adler, 8).toLowerCase();
	}

	static function shortClass(v:Dynamic):String
	{
		var c = Type.getClass(v);
		if (c == null) return Std.string(Type.typeof(v));
		var n = Type.getClassName(c);
		return n.substr(n.lastIndexOf(".") + 1);
	}

	static function quote(s:String):String
	{
		if (s.length > 120) s = s.substr(0, 120) + "…(" + s.length + ")";
		return '"' + StringTools.replace(StringTools.replace(s, "\n", "\\n"), '"', '\\"') + '"';
	}

	static function bytes(values:Array<Int>):ByteArray
	{
		var b = new ByteArray();
		for (v in values) b.writeByte(v);
		b.position = 0;
		return b;
	}

	static function textBytes(s:String):ByteArray
	{
		var b = new ByteArray();
		b.writeUTFBytes(s);
		b.position = 0;
		return b;
	}

	static function repeat(s:String, n:Int):String
	{
		var b = new StringBuf();
		for (i in 0...n) b.add(s);
		return b.toString();
	}

	static function line(name:String, text:String):Void
	{
		var l = "CLI|" + name + "|" + text;
		#if flash
		flash.Lib.trace(l);
		#elseif js
		js.Browser.console.log(l);
		#else
		Sys.println(l);
		#end
	}

	function quit():Void
	{
		#if air
		flash.desktop.NativeApplication.nativeApplication.exit(0);
		#elseif sys
		Sys.exit(0);
		#end
	}
}

#if flash
private typedef ByteArrayData = flash.utils.ByteArray;
#else
private typedef ByteArrayData = openfl.utils.ByteArray.ByteArrayData;
#end
