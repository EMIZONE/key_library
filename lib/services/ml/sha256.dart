import 'dart:typed_data';

const List<int> _roundConstants = <int>[
  0x428a2f98,
  0x71374491,
  0xb5c0fbcf,
  0xe9b5dba5,
  0x3956c25b,
  0x59f111f1,
  0x923f82a4,
  0xab1c5ed5,
  0xd807aa98,
  0x12835b01,
  0x243185be,
  0x550c7dc3,
  0x72be5d74,
  0x80deb1fe,
  0x9bdc06a7,
  0xc19bf174,
  0xe49b69c1,
  0xefbe4786,
  0x0fc19dc6,
  0x240ca1cc,
  0x2de92c6f,
  0x4a7484aa,
  0x5cb0a9dc,
  0x76f988da,
  0x983e5152,
  0xa831c66d,
  0xb00327c8,
  0xbf597fc7,
  0xc6e00bf3,
  0xd5a79147,
  0x06ca6351,
  0x14292967,
  0x27b70a85,
  0x2e1b2138,
  0x4d2c6dfc,
  0x53380d13,
  0x650a7354,
  0x766a0abb,
  0x81c2c92e,
  0x92722c85,
  0xa2bfe8a1,
  0xa81a664b,
  0xc24b8b70,
  0xc76c51a3,
  0xd192e819,
  0xd6990624,
  0xf40e3585,
  0x106aa070,
  0x19a4c116,
  0x1e376c08,
  0x2748774c,
  0x34b0bcb5,
  0x391c0cb3,
  0x4ed8aa4a,
  0x5b9cca4f,
  0x682e6ff3,
  0x748f82ee,
  0x78a5636f,
  0x84c87814,
  0x8cc70208,
  0x90befffa,
  0xa4506ceb,
  0xbef9a3f7,
  0xc67178f2,
];

const List<int> _initialHash = <int>[
  0x6a09e667,
  0xbb67ae85,
  0x3c6ef372,
  0xa54ff53a,
  0x510e527f,
  0x9b05688c,
  0x1f83d9ab,
  0x5be0cd19,
];

int _u32(int value) => value & 0xffffffff;

int _rotateRight(int value, int amount) {
  final shifted = _u32(value);
  return _u32((shifted >> amount) | (shifted << (32 - amount)));
}

String sha256Hex(List<int> input) {
  final bitLength = input.length * 8;
  final paddedLength = ((input.length + 9 + 63) ~/ 64) * 64;
  final padded = Uint8List(paddedLength);
  for (var i = 0; i < input.length; i++) {
    padded[i] = input[i] & 0xff;
  }
  padded[input.length] = 0x80;
  final lengthOffset = paddedLength - 8;
  final highBits = _u32(bitLength ~/ 0x100000000);
  final lowBits = _u32(bitLength);
  for (var i = 0; i < 4; i++) {
    padded[lengthOffset + i] = (highBits >> (24 - i * 8)) & 0xff;
    padded[lengthOffset + 4 + i] = (lowBits >> (24 - i * 8)) & 0xff;
  }

  final hash = List<int>.from(_initialHash);
  final words = List<int>.filled(64, 0);
  for (var offset = 0; offset < paddedLength; offset += 64) {
    for (var i = 0; i < 16; i++) {
      final index = offset + i * 4;
      words[i] =
          (padded[index] << 24) |
          (padded[index + 1] << 16) |
          (padded[index + 2] << 8) |
          padded[index + 3];
    }
    for (var i = 16; i < 64; i++) {
      final s0 =
          _rotateRight(words[i - 15], 7) ^
          _rotateRight(words[i - 15], 18) ^
          (words[i - 15] >> 3);
      final s1 =
          _rotateRight(words[i - 2], 17) ^
          _rotateRight(words[i - 2], 19) ^
          (words[i - 2] >> 10);
      words[i] = _u32(words[i - 16] + s0 + words[i - 7] + s1);
    }

    var a = hash[0];
    var b = hash[1];
    var c = hash[2];
    var d = hash[3];
    var e = hash[4];
    var f = hash[5];
    var g = hash[6];
    var h = hash[7];

    for (var i = 0; i < 64; i++) {
      final s1 = _rotateRight(e, 6) ^ _rotateRight(e, 11) ^ _rotateRight(e, 25);
      final choice = (e & f) ^ ((~e & 0xffffffff) & g);
      final temp1 = _u32(h + s1 + choice + _roundConstants[i] + words[i]);
      final s0 = _rotateRight(a, 2) ^ _rotateRight(a, 13) ^ _rotateRight(a, 22);
      final majority = (a & b) ^ (a & c) ^ (b & c);
      final temp2 = _u32(s0 + majority);

      h = g;
      g = f;
      f = e;
      e = _u32(d + temp1);
      d = c;
      c = b;
      b = a;
      a = _u32(temp1 + temp2);
    }

    hash[0] = _u32(hash[0] + a);
    hash[1] = _u32(hash[1] + b);
    hash[2] = _u32(hash[2] + c);
    hash[3] = _u32(hash[3] + d);
    hash[4] = _u32(hash[4] + e);
    hash[5] = _u32(hash[5] + f);
    hash[6] = _u32(hash[6] + g);
    hash[7] = _u32(hash[7] + h);
  }

  final buffer = StringBuffer();
  for (final value in hash) {
    buffer.write(value.toRadixString(16).padLeft(8, '0'));
  }
  return buffer.toString();
}
