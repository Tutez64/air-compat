package aircompat._internal;

import openfl.errors.ArgumentError;
import openfl.errors.IllegalOperationError;
import openfl.errors.IOError;
import openfl.errors.RangeError;
import openfl.errors.TypeError;

/**
	The errors AIR's runtime throws, with its numbers and messages: OpenFL's error classes take only
	a message.
**/
@:noCompletion class Errors
{
	public static function withID<T:openfl.errors.Error>(error:T, id:Int):T
	{
		@:privateAccess error.errorID = id;
		return error;
	}

	/** TypeError #2007, for a parameter that must not be null. */
	public static function nonNull(parameter:String):TypeError
	{
		return withID(new TypeError("Error #2007: Parameter " + parameter + " must be non-null."), 2007);
	}

	/** ArgumentError #1508, for an argument whose value is refused. */
	public static function invalidArgument(argument:String):ArgumentError
	{
		return withID(new ArgumentError("Error #1508: The value specified for argument " + argument + " is invalid."), 1508);
	}

	public static function outOfBounds():RangeError
	{
		return withID(new RangeError("Error #2006: The supplied index is out of bounds."), 2006);
	}

	public static function io(id:Int):IOError
	{
		var message = switch (id)
		{
			case 3000: "Illegal path name.";
			case 3003: "File or directory does not exist.";
			case 3006: "Not a file.";
			case 3007: "Not a directory.";
			default: "";
		}
		return withID(new IOError("Error #" + id + ": " + message), id);
	}

	/** IllegalOperationError #2014, which AIR throws for a folder it cannot work in. */
	public static function notAvailable():IllegalOperationError
	{
		return withID(new IllegalOperationError("Error #2014: Feature is not available at this time."), 2014);
	}
}

/** AIR's MemoryError, which OpenFL does not have. */
@:noCompletion class MemoryError extends openfl.errors.Error
{
	public function new()
	{
		super("Error #1000: The system is out of memory.", 1000);
		name = "MemoryError";
	}
}
