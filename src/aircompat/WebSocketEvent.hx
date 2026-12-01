package aircompat;

#if air
/**
	In AIR, the runtime's `flash.events.WebSocketEvent`.
**/
typedef WebSocketEvent = flash.events.WebSocketEvent;
#elseif !flash
import openfl.events.Event;
import openfl.utils.ByteArray;

/**
	A message an `air.net.WebSocket` received, as AIR's `flash.events.WebSocketEvent` describes it.

	AIR's class is in the `flash.events` package, which OpenFL maps to its own: this one is the
	library's, with the same members and the same event type, `websocketData`. In AIR, this name is
	the runtime's class, so code that imports it works on every target. Code that listens by the
	type's name needs no import at all.
**/
class WebSocketEvent extends Event
{
	/**
		The type of the event a WebSocket dispatches for each message it receives.
	**/
	public static inline var DATA:String = "websocketData";

	/**
		The message's bytes, from the start: as in AIR, reading this property puts them back at
		position 0.
	**/
	public var data(get, never):ByteArray;

	/**
		How the message came: `WebSocket.fmtTEXT` or `WebSocket.fmtBINARY`.
	**/
	public var format(get, never):UInt;

	/**
		The message as text, for a text message, or null for a binary one.
	**/
	public var stringData(get, never):String;

	@:noCompletion private var __data:ByteArray;
	@:noCompletion private var __format:UInt;

	public function new(type:String, format:UInt, data:ByteArray)
	{
		super(type, false, false);
		__format = format;
		__data = data;
	}

	public override function clone():Event
	{
		var event = new WebSocketEvent(type, __format, __data);
		event.target = target;
		event.currentTarget = currentTarget;
		event.eventPhase = eventPhase;
		return event;
	}

	public override function toString():String
	{
		return __formatToString("WebSocketEvent", ["type", "format"]);
	}

	@:noCompletion private function get_data():ByteArray
	{
		__data.position = 0;
		return __data;
	}

	@:noCompletion private function get_format():UInt
	{
		return __format;
	}

	@:noCompletion private function get_stringData():String
	{
		if (__format != 1) return null;
		__data.position = 0;
		return __data.readUTFBytes(__data.length);
	}
}
#end
