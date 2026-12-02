package air.net;

import aircompat.WebSocketEvent;
import lime.net.WebSocketError;
import openfl.errors.ArgumentError;
import openfl.errors.IllegalOperationError;
import openfl.errors.IOError;
import openfl.errors.SecurityError;
import openfl.events.Event;
import openfl.events.EventDispatcher;
import openfl.events.IOErrorEvent;
import openfl.events.SecurityErrorEvent;
import openfl.net.Socket;
import openfl.utils.ByteArray;
import openfl.Vector;
import haxe.io.Bytes;

/**
	AIR's WebSocket client (`air.net.WebSocket`, AIR 51), over Lime's `lime.net.WebSocket`.

	It behaves as AIR 51.4 does, as tests/conformance records it: the same events, in the same
	order, the same errors thrown with the same numbers, and the same states. Where AIR fails
	(a text message that is not ASCII never arrives, a close frame without a code throws from the
	runtime, a ping inside a fragmented message ends up in its data, `close()` before `connect()`
	crashes the process), this does what RFC 6455 says instead, as tests/conformance/divergences.txt
	lists.

	Events: `connect`, `websocketData` (an `aircompat.WebSocketEvent`), `close` when the server
	ends the connection (not after `close()`), `ioError`, and `certificateError`, a cancelable
	`SecurityErrorEvent`: calling `preventDefault()` on it connects again without checking the
	server's certificate, as AIR does.
**/
class WebSocket extends EventDispatcher
{
	public static inline var fmtTEXT:UInt = 1;
	public static inline var fmtBINARY:UInt = 2;
	public static inline var fmtCLOSE:UInt = 8;
	public static inline var fmtPING:UInt = 9;
	public static inline var fmtPONG:UInt = 10;

	/**
		The close code of the closing handshake the server began, or -1 until it has.
	**/
	public var closeReason(get, never):Int;

	/**
		The subprotocol the server chose. Set before `connect`, it is only read back: AIR does not
		offer it to the server either, `connect`'s `protocols` do.
	**/
	public var protocol(get, set):String;

	@:noCompletion private var __closeReason:Int = -1;
	@:noCompletion private var __protocol:String = null;
	@:noCompletion private var __socket:lime.net.WebSocket;
	@:noCompletion private var __state:State = IDLE;
	@:noCompletion private var __url:String;
	@:noCompletion private var __host:String;
	@:noCompletion private var __protocols:Array<String>;

	public function new()
	{
		super();
	}

	/**
		Closes the connection with `reasonCode`: the server answers, and no `close` event follows,
		as in AIR. While connecting, AIR goes on connecting, and so does this.
	**/
	public function close(reasonCode:UInt = 1000):Void
	{
		switch (__state)
		{
			case OPEN:
				__state = CLOSED;
				__socket.close(reasonCode);
			case CONNECTING:
			default:
				throw __error(new IOError("Error #2002: Operation attempted on invalid socket."), 2002);
		}
	}

	/**
		Connects to a `ws://` or `wss://` URL, offering `protocols` as subprotocols.
	**/
	public function connect(url:String, protocols:Vector<String> = null):Void
	{
		if (__state == CONNECTING || __state == OPEN)
		{
			throw __error(new IllegalOperationError("Error #2082: Connect failed because the object is already connected."), 2082);
		}

		var scheme = url.indexOf("://") > 0 ? url.substr(0, url.indexOf("://")).toLowerCase() : "";
		if (scheme != "ws" && scheme != "wss")
		{
			throw __error(new ArgumentError("Error #2147: Forbidden protocol in URL " + url + "."), 2147);
		}

		var authority = url.substr(scheme.length + 3);
		for (end in ["/", "?", "#"])
		{
			var index = authority.indexOf(end);
			if (index >= 0) authority = authority.substr(0, index);
		}
		var host = authority;
		var colon = authority.lastIndexOf(":");
		if (colon >= 0 && authority.indexOf("]") < colon)
		{
			host = authority.substr(0, colon);
			var port = Std.parseInt(authority.substr(colon + 1));
			if (port == null || port <= 0 || port > 65535)
			{
				throw __error(new SecurityError("Error #2003: Invalid socket port number specified."), 2003);
			}
		}

		__url = url;
		__host = host;
		__protocols = protocols != null ? [for (p in protocols) p] : null;
		__closeReason = -1;
		__open(true);
	}

	/**
		Sends a message: text (`fmtTEXT`) or binary (`fmtBINARY`) from a `String` or a `ByteArray`,
		a ping (`fmtPING`), or a close (`fmtCLOSE`). Before the connection is open, the message is
		dropped, as in AIR; once it is closed, `IOError` #2002 is thrown.

		A pong nobody asked for needs a Lime with `lime.net.WebSocket.pong`, and is dropped without
		one. A frame of a reserved opcode, which AIR sends, is dropped: Lime cannot send one.
	**/
	public function sendMessage(opcode:UInt, data:Dynamic):Void
	{
		var bytes:Bytes = null;
		if ((data is String))
		{
			bytes = Bytes.ofString((data : String));
		}
		else if ((data is ByteArrayData))
		{
			var array:ByteArray = (data : ByteArrayData);
			bytes = Bytes.alloc(array.length);
			bytes.blit(0, (array : ByteArrayData), 0, array.length);
		}
		else
		{
			throw __error(new ArgumentError("Error #1508: The value specified for argument data is invalid."), 1508);
		}

		switch (__state)
		{
			case OPEN:
			case CONNECTING:
				return;
			default:
				throw __error(new IOError("Error #2002: Operation attempted on invalid socket."), 2002);
		}

		switch (opcode)
		{
			case fmtTEXT:
				__socket.sendText(bytes.toString());
			case fmtBINARY:
				__socket.send(bytes);
			case fmtPING:
				__socket.ping(bytes);
			case fmtPONG:
				// lime.net.WebSocket.pong is newer than Lime 8.4.0: without it, the pong is dropped
				var pong = Reflect.field(__socket, "pong");
				if (pong != null) Reflect.callMethod(__socket, pong, [bytes]);
			case fmtCLOSE:
				__state = CLOSED;
				__socket.close(bytes.length >= 2 ? (bytes.get(0) << 8) | bytes.get(1) : 1000,
					bytes.length > 2 ? bytes.getString(2, bytes.length - 2) : null);
			default:
		}
	}

	/**
		Not available: AIR takes a socket a ServerSocket accepted and serves WebSocket over it,
		which Lime's WebSocket cannot.
	**/
	public function startServer(s:Socket):Void
	{
		throw new IllegalOperationError("air-compat: WebSocket.startServer is not available, only the client side is");
	}

	@:noCompletion private function __open(verifyCertificates:Bool):Void
	{
		var socket = new lime.net.WebSocket();
		__socket = socket;
		__state = CONNECTING;

		// AIR limits neither the size of a message nor how long the server may stay silent
		socket.maxMessageSize = 0;
		socket.idleTimeout = 0;
		socket.pingInterval = 0;
		socket.verifyCertificates = verifyCertificates;

		var opened = false;

		socket.onConnect.add(function()
		{
			if (__socket != socket) return;
			opened = true;
			__state = OPEN;
			if (socket.protocol != null && socket.protocol != "") __protocol = socket.protocol;
			dispatchEvent(new Event(Event.CONNECT));
		});

		socket.onText.add(function(text:String)
		{
			if (__socket != socket) return;
			var data = new ByteArray();
			data.writeUTFBytes(text);
			data.position = 0;
			dispatchEvent(new WebSocketEvent(WebSocketEvent.DATA, fmtTEXT, data));
		});

		socket.onData.add(function(bytes:Bytes)
		{
			if (__socket != socket) return;
			dispatchEvent(new WebSocketEvent(WebSocketEvent.DATA, fmtBINARY, ByteArray.fromBytes(bytes)));
		});

		socket.onError.add(function(error:WebSocketError, message:String)
		{
			#if aircompat_debug
			trace("lime onError " + error + " " + message + " opened=" + opened);
			#end
			if (__socket != socket || opened) return;
			__state = CLOSED;

			if (error == WebSocketError.CERTIFICATE_REJECTED)
			{
				var event = new SecurityErrorEvent("certificateError", false, true, __certificateText(message), 0);
				dispatchEvent(event);
				if (event.isDefaultPrevented())
				{
					__open(false);
					return;
				}
				__ioError(false);
				return;
			}

			// A handshake the server answered goes by the URL, a connection that failed by the host
			__ioError(error == WebSocketError.REFUSED);

			// A server that answers the upgrade with another status than 101 ends the connection
			// after its answer, and AIR passes that on as close. Lime's message carries the status.
			if (error == WebSocketError.REFUSED)
			{
				var status = ~/HTTP\/\d\.\d (\d{3})/;
				if (status.match(message) && status.matched(1) != "101")
				{
					dispatchEvent(new Event(Event.CLOSE));
				}
			}
		});

		socket.onClose.add(function(code:Int, reason:String)
		{
			#if aircompat_debug
			trace("lime onClose " + code + " " + reason + " opened=" + opened + " state=" + __state);
			#end
			if (__socket != socket || !opened) return;

			// AIR dispatches close when the server ends the connection, not after close()
			if (__state == CLOSED) return;
			__state = CLOSED;
			if (code != 1006) __closeReason = code;
			dispatchEvent(new Event(Event.CLOSE));
		});

		// AIR sends a fragment with the request, as Lime does on native targets; a browser refuses
		// a WebSocket URL that has one, so it is left out there
		#if js
		var url = __url.indexOf("#") >= 0 ? __url.substr(0, __url.indexOf("#")) : __url;
		#else
		var url = __url;
		#end
		socket.connect(url, __protocols, 20000);
	}

	/**
		An error with AIR's number: OpenFL's error classes take only a message.
	**/
	@:noCompletion private static function __error<T:openfl.errors.Error>(error:T, id:Int):T
	{
		@:privateAccess error.errorID = id;
		return error;
	}

	@:noCompletion private function __ioError(withURL:Bool):Void
	{
		var text = "Error #2031: Socket Error.";
		if (withURL)
		{
			text += " URL: " + __url;
		}
		else if (__host != null && __host != "")
		{
			text += " URL: " + __host;
		}
		dispatchEvent(new IOErrorEvent(IOErrorEvent.IO_ERROR, false, false, text, 2031));
	}

	@:noCompletion private function __certificateText(message:String):String
	{
		var lower = message != null ? message.toLowerCase() : "";
		if (lower.indexOf("self") >= 0 && lower.indexOf("signed") >= 0) return "Certificate for socket server is self-signed";
		return message;
	}

	@:noCompletion private function get_closeReason():Int
	{
		return __closeReason;
	}

	@:noCompletion private function get_protocol():String
	{
		return __protocol;
	}

	@:noCompletion private function set_protocol(value:String):String
	{
		return __protocol = value;
	}
}

@:noCompletion private enum State
{
	IDLE;
	CONNECTING;
	OPEN;
	CLOSED;
}

@:noCompletion private typedef ByteArrayData = openfl.utils.ByteArray.ByteArrayData;
