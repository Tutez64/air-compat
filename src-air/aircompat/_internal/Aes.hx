package aircompat._internal;

import haxe.io.Bytes;

/**
	AES (FIPS 197) in CBC mode without padding, with 128, 192 and 256 bit keys: what AIR's
	air.security.Encryption does, which neither Haxe nor Lime offers.
**/
@:noCompletion class Aes
{
	static var SBOX:Bytes;
	static var INVERSE:Bytes;

	public static function cbc(data:Bytes, key:Bytes, iv:Bytes, encrypt:Bool):Bytes
	{
		init();
		var w = expand(key);
		var rounds = (key.length >> 2) + 6;
		var out = Bytes.alloc(data.length);
		var previous = iv.sub(0, 16);
		var block = Bytes.alloc(16);
		var offset = 0;
		while (offset < data.length)
		{
			if (encrypt)
			{
				for (i in 0...16) block.set(i, data.get(offset + i) ^ previous.get(i));
				cipher(block, w, rounds);
				out.blit(offset, block, 0, 16);
				previous = block.sub(0, 16);
			}
			else
			{
				block.blit(0, data, offset, 16);
				inverseCipher(block, w, rounds);
				for (i in 0...16) out.set(offset + i, block.get(i) ^ previous.get(i));
				previous = data.sub(offset, 16);
			}
			offset += 16;
		}
		return out;
	}

	static function init():Void
	{
		if (SBOX != null) return;
		SBOX = Bytes.alloc(256);
		INVERSE = Bytes.alloc(256);
		// The S-box from the multiplicative inverse in GF(2^8) and the affine transform
		var p = 1, q = 1;
		do
		{
			p = p ^ ((p << 1) & 0xFF) ^ ((p & 0x80) != 0 ? 0x1B : 0);
			q ^= q << 1;
			q ^= q << 2;
			q ^= q << 4;
			q &= 0xFF;
			if ((q & 0x80) != 0) q ^= 0x09;
			var x = q ^ rotl8(q, 1) ^ rotl8(q, 2) ^ rotl8(q, 3) ^ rotl8(q, 4) ^ 0x63;
			SBOX.set(p, x);
			INVERSE.set(x, p);
		}
		while (p != 1);
		SBOX.set(0, 0x63);
		INVERSE.set(0x63, 0);
	}

	static inline function rotl8(x:Int, s:Int):Int
	{
		return ((x << s) | (x >> (8 - s))) & 0xFF;
	}

	static inline function xtime(x:Int):Int
	{
		return ((x << 1) ^ ((x & 0x80) != 0 ? 0x1B : 0)) & 0xFF;
	}

	static function mul(a:Int, b:Int):Int
	{
		var r = 0;
		while (b != 0)
		{
			if ((b & 1) != 0) r ^= a;
			a = xtime(a);
			b >>= 1;
		}
		return r;
	}

	/** The round keys, as bytes: 16 for each round and one more. */
	static function expand(key:Bytes):Bytes
	{
		var nk = key.length >> 2;
		var rounds = nk + 6;
		var w = Bytes.alloc(16 * (rounds + 1));
		w.blit(0, key, 0, key.length);
		var rcon = 1;
		var t = Bytes.alloc(4);
		for (i in nk...4 * (rounds + 1))
		{
			t.blit(0, w, (i - 1) * 4, 4);
			if (i % nk == 0)
			{
				var first = t.get(0);
				t.set(0, SBOX.get(t.get(1)) ^ rcon);
				t.set(1, SBOX.get(t.get(2)));
				t.set(2, SBOX.get(t.get(3)));
				t.set(3, SBOX.get(first));
				rcon = xtime(rcon);
			}
			else if (nk > 6 && i % nk == 4)
			{
				for (j in 0...4) t.set(j, SBOX.get(t.get(j)));
			}
			for (j in 0...4) w.set(i * 4 + j, w.get((i - nk) * 4 + j) ^ t.get(j));
		}
		return w;
	}

	static function addRoundKey(s:Bytes, w:Bytes, round:Int):Void
	{
		for (i in 0...16) s.set(i, s.get(i) ^ w.get(round * 16 + i));
	}

	static function cipher(s:Bytes, w:Bytes, rounds:Int):Void
	{
		addRoundKey(s, w, 0);
		for (round in 1...rounds + 1)
		{
			for (i in 0...16) s.set(i, SBOX.get(s.get(i)));
			shiftRows(s);
			if (round != rounds) mixColumns(s);
			addRoundKey(s, w, round);
		}
	}

	static function inverseCipher(s:Bytes, w:Bytes, rounds:Int):Void
	{
		addRoundKey(s, w, rounds);
		var round = rounds - 1;
		while (round >= 0)
		{
			inverseShiftRows(s);
			for (i in 0...16) s.set(i, INVERSE.get(s.get(i)));
			addRoundKey(s, w, round);
			if (round != 0) inverseMixColumns(s);
			round--;
		}
	}

	// The state is column after column: byte r + 4c is row r of column c
	static function shiftRows(s:Bytes):Void
	{
		var t = s.sub(0, 16);
		for (r in 1...4) for (c in 0...4) s.set(r + 4 * c, t.get(r + 4 * ((c + r) % 4)));
	}

	static function inverseShiftRows(s:Bytes):Void
	{
		var t = s.sub(0, 16);
		for (r in 1...4) for (c in 0...4) s.set(r + 4 * ((c + r) % 4), t.get(r + 4 * c));
	}

	static function mixColumns(s:Bytes):Void
	{
		for (c in 0...4)
		{
			var a0 = s.get(4 * c), a1 = s.get(4 * c + 1), a2 = s.get(4 * c + 2), a3 = s.get(4 * c + 3);
			s.set(4 * c, xtime(a0) ^ (xtime(a1) ^ a1) ^ a2 ^ a3);
			s.set(4 * c + 1, a0 ^ xtime(a1) ^ (xtime(a2) ^ a2) ^ a3);
			s.set(4 * c + 2, a0 ^ a1 ^ xtime(a2) ^ (xtime(a3) ^ a3));
			s.set(4 * c + 3, (xtime(a0) ^ a0) ^ a1 ^ a2 ^ xtime(a3));
		}
	}

	static function inverseMixColumns(s:Bytes):Void
	{
		for (c in 0...4)
		{
			var a0 = s.get(4 * c), a1 = s.get(4 * c + 1), a2 = s.get(4 * c + 2), a3 = s.get(4 * c + 3);
			s.set(4 * c, mul(a0, 14) ^ mul(a1, 11) ^ mul(a2, 13) ^ mul(a3, 9));
			s.set(4 * c + 1, mul(a0, 9) ^ mul(a1, 14) ^ mul(a2, 11) ^ mul(a3, 13));
			s.set(4 * c + 2, mul(a0, 13) ^ mul(a1, 9) ^ mul(a2, 14) ^ mul(a3, 11));
			s.set(4 * c + 3, mul(a0, 11) ^ mul(a1, 13) ^ mul(a2, 9) ^ mul(a3, 14));
		}
	}
}
