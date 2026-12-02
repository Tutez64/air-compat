package aircompat._internal;

import haxe.io.Bytes;

/**
	Bytes from the system's cryptographically secure generator: crypto.getRandomValues in a
	browser, BCryptGenRandom on Windows (C++ only), /dev/urandom elsewhere.
**/
#if cpp
@:cppFileCode('#ifdef HX_WINDOWS\n#include <windows.h>\n#include <bcrypt.h>\n#pragma comment(lib, "bcrypt.lib")\n#endif')
#end
@:noCompletion class SecureRandom
{
	public static function bytes(size:Int):Bytes
	{
		var out = Bytes.alloc(size);
		if (size == 0) return out;
		#if js
		var crypto:Dynamic = js.Syntax.code("(typeof globalThis !== 'undefined' ? globalThis : window).crypto");
		var view = new js.lib.Uint8Array(out.getData());
		var offset = 0;
		// getRandomValues fills at most 65536 bytes at a time
		while (offset < size)
		{
			var length = size - offset > 65536 ? 65536 : size - offset;
			crypto.getRandomValues(view.subarray(offset, offset + length));
			offset += length;
		}
		#elseif sys
		#if cpp
		// Windows has no /dev/urandom: the C++ target asks the system (whether the target is Windows is
		// the C++ compiler's to say, a Haxe define is only there in Lime's builds)
		var status = __windows(out, size);
		if (status == 0) return out;
		if (status != -1) throw new openfl.errors.IllegalOperationError("air-compat: BCryptGenRandom failed (" + status + ")");
		#end
		if (!sys.FileSystem.exists("/dev/urandom"))
		{
			throw new openfl.errors.IllegalOperationError("air-compat: no secure random source on this target (needs /dev/urandom, or C++ on Windows)");
		}
		var input = sys.io.File.read("/dev/urandom", true);
		input.readFullBytes(out, 0, size);
		input.close();
		#else
		throw new openfl.errors.IllegalOperationError("air-compat: no secure random source on this target");
		#end
		return out;
	}

	#if cpp
	/** BCryptGenRandom's status on Windows, -1 elsewhere. */
	@:functionCode('
		#ifdef HX_WINDOWS
		return (int)BCryptGenRandom(NULL, (PUCHAR)out->b->getBase(), (ULONG)size, BCRYPT_USE_SYSTEM_PREFERRED_RNG);
		#else
		return -1;
		#endif
	')
	static function __windows(out:Bytes, size:Int):Int
	{
		return -1;
	}
	#end
}
