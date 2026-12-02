package aircompat._internal;

import haxe.io.Bytes;

/**
	SHA-512 (FIPS 180-4), which Haxe's standard library does not have.

	Each 64-bit word is two Ints, its high and its low half, added 16 bits at a time as
	haxe.crypto.Sha256 adds: haxe.Int64's operations make functions too deep for Neko.
**/
@:noCompletion class Sha512
{
	static var K:haxe.ds.Vector<Int>;

	// The result of add(), high and low half
	static var rh:Int;
	static var rl:Int;

	public static function make(data:Bytes):Bytes
	{
		if (K == null)
		{
			K = new haxe.ds.Vector<Int>(160);
			for (i in 0...160) K[i] = Std.parseInt("0x" + ROUNDS.substr(i * 8, 8));
		}
		var h = new haxe.ds.Vector<Int>(16);
		for (i in 0...16) h[i] = Std.parseInt("0x" + INITIAL.substr(i * 8, 8));

		// The message, a 1 bit, zeros, and the length in bits on 128 bits
		var length = data.length;
		var padded = Std.int((length + 17 + 127) / 128) * 128;
		var block = Bytes.alloc(padded);
		block.blit(0, data, 0, length);
		block.set(length, 0x80);
		setInt(block, padded - 8, length >>> 29);
		setInt(block, padded - 4, length << 3);

		var w = new haxe.ds.Vector<Int>(160);
		var offset = 0;
		while (offset < padded)
		{
			for (t in 0...32) w[t] = getInt(block, offset + t * 4);
			for (t in 16...80)
			{
				// σ0(w[t-15]) = rotr 1 ^ rotr 8 ^ shr 7
				var xh = w[(t - 15) * 2], xl = w[(t - 15) * 2 + 1];
				var s0h = ((xh >>> 1) | (xl << 31)) ^ ((xh >>> 8) | (xl << 24)) ^ (xh >>> 7);
				var s0l = ((xl >>> 1) | (xh << 31)) ^ ((xl >>> 8) | (xh << 24)) ^ ((xl >>> 7) | (xh << 25));
				// σ1(w[t-2]) = rotr 19 ^ rotr 61 ^ shr 6
				xh = w[(t - 2) * 2];
				xl = w[(t - 2) * 2 + 1];
				var s1h = ((xh >>> 19) | (xl << 13)) ^ ((xl >>> 29) | (xh << 3)) ^ (xh >>> 6);
				var s1l = ((xl >>> 19) | (xh << 13)) ^ ((xh >>> 29) | (xl << 3)) ^ ((xl >>> 6) | (xh << 26));
				add(w[(t - 16) * 2], w[(t - 16) * 2 + 1], s0h, s0l);
				add(rh, rl, w[(t - 7) * 2], w[(t - 7) * 2 + 1]);
				add(rh, rl, s1h, s1l);
				w[t * 2] = rh;
				w[t * 2 + 1] = rl;
			}

			var ah = h[0], al = h[1], bh = h[2], bl = h[3], ch = h[4], cl = h[5], dh = h[6], dl = h[7];
			var eh = h[8], el = h[9], fh = h[10], fl = h[11], gh = h[12], gl = h[13], hh = h[14], hl = h[15];
			for (t in 0...80)
			{
				// Σ1(e) = rotr 14 ^ rotr 18 ^ rotr 41
				var sh = ((eh >>> 14) | (el << 18)) ^ ((eh >>> 18) | (el << 14)) ^ ((el >>> 9) | (eh << 23));
				var sl = ((el >>> 14) | (eh << 18)) ^ ((el >>> 18) | (eh << 14)) ^ ((eh >>> 9) | (el << 23));
				var chh = (eh & fh) ^ (~eh & gh), chl = (el & fl) ^ (~el & gl);
				add(hh, hl, sh, sl);
				add(rh, rl, chh, chl);
				add(rh, rl, K[t * 2], K[t * 2 + 1]);
				add(rh, rl, w[t * 2], w[t * 2 + 1]);
				var t1h = rh, t1l = rl;
				// Σ0(a) = rotr 28 ^ rotr 34 ^ rotr 39
				sh = ((ah >>> 28) | (al << 4)) ^ ((al >>> 2) | (ah << 30)) ^ ((al >>> 7) | (ah << 25));
				sl = ((al >>> 28) | (ah << 4)) ^ ((ah >>> 2) | (al << 30)) ^ ((ah >>> 7) | (al << 25));
				var majh = (ah & bh) ^ (ah & ch) ^ (bh & ch), majl = (al & bl) ^ (al & cl) ^ (bl & cl);
				add(sh, sl, majh, majl);
				var t2h = rh, t2l = rl;
				hh = gh;
				hl = gl;
				gh = fh;
				gl = fl;
				fh = eh;
				fl = el;
				add(dh, dl, t1h, t1l);
				eh = rh;
				el = rl;
				dh = ch;
				dl = cl;
				ch = bh;
				cl = bl;
				bh = ah;
				bl = al;
				add(t1h, t1l, t2h, t2l);
				ah = rh;
				al = rl;
			}
			var state = [ah, al, bh, bl, ch, cl, dh, dl, eh, el, fh, fl, gh, gl, hh, hl];
			for (i in 0...8)
			{
				add(h[i * 2], h[i * 2 + 1], state[i * 2], state[i * 2 + 1]);
				h[i * 2] = rh;
				h[i * 2 + 1] = rl;
			}
			offset += 128;
		}

		var out = Bytes.alloc(64);
		for (i in 0...16) setInt(out, i * 4, h[i]);
		return out;
	}

	/** The 64-bit sum of (ah, al) and (bh, bl), into rh and rl. */
	static function add(ah:Int, al:Int, bh:Int, bl:Int):Void
	{
		var c0 = (al & 0xFFFF) + (bl & 0xFFFF);
		var c1 = (al >>> 16) + (bl >>> 16) + (c0 >>> 16);
		var c2 = (ah & 0xFFFF) + (bh & 0xFFFF) + (c1 >>> 16);
		var c3 = (ah >>> 16) + (bh >>> 16) + (c2 >>> 16);
		rl = ((c1 & 0xFFFF) << 16) | (c0 & 0xFFFF);
		rh = ((c3 & 0xFFFF) << 16) | (c2 & 0xFFFF);
	}

	static function getInt(b:Bytes, p:Int):Int
	{
		return (b.get(p) << 24) | (b.get(p + 1) << 16) | (b.get(p + 2) << 8) | b.get(p + 3);
	}

	static function setInt(b:Bytes, p:Int, v:Int):Void
	{
		b.set(p, (v >>> 24) & 0xFF);
		b.set(p + 1, (v >>> 16) & 0xFF);
		b.set(p + 2, (v >>> 8) & 0xFF);
		b.set(p + 3, v & 0xFF);
	}

	static var INITIAL:String = "6a09e667f3bcc908bb67ae8584caa73b3c6ef372fe94f82ba54ff53a5f1d36f1"
		+ "510e527fade682d19b05688c2b3e6c1f1f83d9abfb41bd6b5be0cd19137e2179";

	// The 80 round constants, 64 bits each, as hex: Neko refuses an array literal this long
	static var ROUNDS:String = "428a2f98d728ae227137449123ef65cdb5c0fbcfec4d3b2fe9b5dba58189dbbc3956c25bf348b538"
		+ "59f111f1b605d019923f82a4af194f9bab1c5ed5da6d8118d807aa98a303024212835b0145706fbe"
		+ "243185be4ee4b28c550c7dc3d5ffb4e272be5d74f27b896f80deb1fe3b1696b19bdc06a725c71235"
		+ "c19bf174cf692694e49b69c19ef14ad2efbe4786384f25e30fc19dc68b8cd5b5240ca1cc77ac9c65"
		+ "2de92c6f592b02754a7484aa6ea6e4835cb0a9dcbd41fbd476f988da831153b5983e5152ee66dfab"
		+ "a831c66d2db43210b00327c898fb213fbf597fc7beef0ee4c6e00bf33da88fc2d5a79147930aa725"
		+ "06ca6351e003826f142929670a0e6e7027b70a8546d22ffc2e1b21385c26c9264d2c6dfc5ac42aed"
		+ "53380d139d95b3df650a73548baf63de766a0abb3c77b2a881c2c92e47edaee692722c851482353b"
		+ "a2bfe8a14cf10364a81a664bbc423001c24b8b70d0f89791c76c51a30654be30d192e819d6ef5218"
		+ "d69906245565a910f40e35855771202a106aa07032bbd1b819a4c116b8d2d0c81e376c085141ab53"
		+ "2748774cdf8eeb9934b0bcb5e19b48a8391c0cb3c5c95a634ed8aa4ae3418acb5b9cca4f7763e373"
		+ "682e6ff3d6b2b8a3748f82ee5defb2fc78a5636f43172f6084c87814a1f0ab728cc702081a6439ec"
		+ "90befffa23631e28a4506cebde82bde9bef9a3f7b2c67915c67178f2e372532bca273eceea26619c"
		+ "d186b8c721c0c207eada7dd6cde0eb1ef57d4f7fee6ed17806f067aa72176fba0a637dc5a2c898a6"
		+ "113f9804bef90dae1b710b35131c471b28db77f523047d8432caab7b40c724933c9ebe0a15c9bebc"
		+ "431d67c49c100d4c4cc5d4becb3e42b6597f299cfc657e2a5fcb6fab3ad6faec6c44198c4a475817";
}
