/*
 * Quiet Gram QR Code Encoder (pure JS, zero external dependencies).
 * Implements ISO/IEC 18004 Byte mode, Error Correction Level M, Versions 1-10.
 * Written cleanly from the open QR specification so there are no third-party
 * copyright or licensing restrictions.
 */
(function (root) {
  'use strict';

  // GF(256) with primitive polynomial 0x11D (285).
  var EXP = new Uint8Array(512);
  var LOG = new Uint8Array(256);
  (function initGF() {
    var x = 1;
    for (var i = 0; i < 255; i++) {
      EXP[i] = x;
      LOG[x] = i;
      x <<= 1;
      if (x & 0x100) x ^= 0x11d;
    }
    for (var j = 255; j < 512; j++) {
      EXP[j] = EXP[j - 255];
    }
  })();

  function gfMul(a, b) {
    if (a === 0 || b === 0) return 0;
    return EXP[LOG[a] + LOG[b]];
  }

  function rsGeneratorPoly(degree) {
    var poly = [1];
    for (var i = 0; i < degree; i++) {
      var next = new Array(poly.length + 1).fill(0);
      var factor = EXP[i];
      for (var j = 0; j < poly.length; j++) {
        next[j] ^= poly[j];
        next[j + 1] ^= gfMul(poly[j], factor);
      }
      poly = next;
    }
    return poly;
  }

  function rsComputeEC(data, ecCount) {
    var gen = rsGeneratorPoly(ecCount);
    var res = new Uint8Array(ecCount);
    for (var i = 0; i < data.length; i++) {
      var lead = data[i] ^ res[0];
      res.copyWithin(0, 1);
      res[ecCount - 1] = 0;
      if (lead !== 0) {
        for (var j = 0; j < ecCount; j++) {
          res[j] ^= gfMul(gen[j + 1], lead);
        }
      }
    }
    return res;
  }

  // Versions 1-10, Error Correction Level M:
  // [version, totalDataCodewords, ecPerBlock, [[numBlocks, dataPerBlock], ...], alignmentCenters]
  var VERSION_TABLE = [
    null,
    { v: 1, data: 16, ec: 10, blocks: [[1, 16]], align: [] },
    { v: 2, data: 28, ec: 16, blocks: [[1, 28]], align: [6, 18] },
    { v: 3, data: 44, ec: 26, blocks: [[1, 44]], align: [6, 22] },
    { v: 4, data: 64, ec: 18, blocks: [[2, 32]], align: [6, 26] },
    { v: 5, data: 86, ec: 24, blocks: [[2, 43]], align: [6, 30] },
    { v: 6, data: 108, ec: 16, blocks: [[4, 27]], align: [6, 34] },
    { v: 7, data: 124, ec: 18, blocks: [[4, 31]], align: [6, 22, 38] },
    { v: 8, data: 154, ec: 22, blocks: [[2, 38], [2, 39]], align: [6, 24, 42] },
    { v: 9, data: 182, ec: 22, blocks: [[3, 36], [2, 37]], align: [6, 26, 46] },
    { v: 10, data: 216, ec: 26, blocks: [[4, 43], [1, 44]], align: [6, 28, 50] },
  ];

  // BCH(18, 6) version info strings for versions 7-10.
  var VERSION_INFO = {
    7: 0x07c94,
    8: 0x085bc,
    9: 0x09a99,
    10: 0x0a4d3,
  };

  function encodeUTF8(str) {
    if (typeof TextEncoder !== 'undefined') {
      return Array.from(new TextEncoder().encode(str));
    }
    var out = [];
    for (var i = 0; i < str.length; i++) {
      var c = str.charCodeAt(i);
      if (c < 0x80) out.push(c);
      else if (c < 0x800) {
        out.push(0xc0 | (c >> 6), 0x80 | (c & 0x3f));
      } else {
        out.push(0xe0 | (c >> 12), 0x80 | ((c >> 6) & 0x3f), 0x80 | (c & 0x3f));
      }
    }
    return out;
  }

  function selectVersion(byteLen) {
    for (var v = 1; v < VERSION_TABLE.length; v++) {
      var spec = VERSION_TABLE[v];
      var countBits = v <= 9 ? 8 : 16;
      var totalBits = 4 + countBits + byteLen * 8;
      if (totalBits <= spec.data * 8) return spec;
    }
    throw new Error('QR payload too long (max 213 UTF-8 bytes at EC level M).');
  }

  function buildDataCodewords(bytes, spec) {
    var bits = [];
    function pushBits(val, len) {
      for (var i = len - 1; i >= 0; i--) bits.push((val >>> i) & 1);
    }

    // Mode indicator: Byte (0100)
    pushBits(0b0100, 4);
    pushBits(bytes.length, spec.v <= 9 ? 8 : 16);
    for (var i = 0; i < bytes.length; i++) pushBits(bytes[i], 8);

    var maxBits = spec.data * 8;
    var terminator = Math.min(4, maxBits - bits.length);
    for (var t = 0; t < terminator; t++) bits.push(0);
    while (bits.length % 8 !== 0) bits.push(0);

    var codewords = [];
    for (var b = 0; b < bits.length; b += 8) {
      var byte = 0;
      for (var k = 0; k < 8; k++) byte = (byte << 1) | bits[b + k];
      codewords.push(byte);
    }

    var pads = [0xec, 0x11];
    var p = 0;
    while (codewords.length < spec.data) {
      codewords.push(pads[p & 1]);
      p++;
    }
    return codewords;
  }

  function interleaveBlocks(codewords, spec) {
    var dataBlocks = [];
    var ecBlocks = [];
    var offset = 0;
    for (var g = 0; g < spec.blocks.length; g++) {
      var count = spec.blocks[g][0];
      var len = spec.blocks[g][1];
      for (var b = 0; b < count; b++) {
        var block = codewords.slice(offset, offset + len);
        offset += len;
        dataBlocks.push(block);
        ecBlocks.push(rsComputeEC(block, spec.ec));
      }
    }

    var result = [];
    var maxDataLen = 0;
    for (var i = 0; i < dataBlocks.length; i++) {
      if (dataBlocks[i].length > maxDataLen) maxDataLen = dataBlocks[i].length;
    }
    for (var c = 0; c < maxDataLen; c++) {
      for (var d = 0; d < dataBlocks.length; d++) {
        if (c < dataBlocks[d].length) result.push(dataBlocks[d][c]);
      }
    }
    for (var e = 0; e < spec.ec; e++) {
      for (var f = 0; f < ecBlocks.length; f++) {
        result.push(ecBlocks[f][e]);
      }
    }
    return result;
  }

  function formatBitsForMask(mask) {
    // EC level M = 00
    var data = (0b00 << 3) | mask;
    var rem = data << 10;
    var poly = 0x537;
    for (var i = 14; i >= 10; i--) {
      if ((rem >>> i) & 1) rem ^= poly << (i - 10);
    }
    return ((data << 10) | rem) ^ 0x5412;
  }

  function createMatrix(size) {
    var mat = [];
    for (var r = 0; r < size; r++) mat.push(new Int8Array(size).fill(-1));
    return mat;
  }

  function placeFinder(mat, isFunc, row, col) {
    var size = mat.length;
    for (var dr = -1; dr <= 7; dr++) {
      for (var dc = -1; dc <= 7; dc++) {
        var r = row + dr;
        var c = col + dc;
        if (r < 0 || c < 0 || r >= size || c >= size) continue;
        var dark = false;
        if (dr >= 0 && dr <= 6 && dc >= 0 && dc <= 6) {
          var border = dr === 0 || dr === 6 || dc === 0 || dc === 6;
          var center = dr >= 2 && dr <= 4 && dc >= 2 && dc <= 4;
          dark = border || center;
        }
        mat[r][c] = dark ? 1 : 0;
        isFunc[r][c] = 1;
      }
    }
  }

  function placeAlignment(mat, isFunc, row, col) {
    for (var dr = -2; dr <= 2; dr++) {
      for (var dc = -2; dc <= 2; dc++) {
        var r = row + dr;
        var c = col + dc;
        if (isFunc[r][c]) continue;
        var dist = Math.max(Math.abs(dr), Math.abs(dc));
        mat[r][c] = dist === 1 ? 0 : 1;
        isFunc[r][c] = 1;
      }
    }
  }

  function reserveFormat(mat, isFunc) {
    var size = mat.length;
    for (var i = 0; i < 9; i++) {
      if (i !== 6) {
        isFunc[8][i] = 1;
        isFunc[i][8] = 1;
      }
    }
    for (var j = 0; j < 8; j++) {
      isFunc[8][size - 1 - j] = 1;
      isFunc[size - 1 - j][8] = 1;
    }
    mat[size - 8][8] = 1; // Dark module
    isFunc[size - 8][8] = 1;
  }

  function writeFormat(mat, mask) {
    var size = mat.length;
    var bits = formatBitsForMask(mask);
    var coordsA = [
      [8, 0], [8, 1], [8, 2], [8, 3], [8, 4], [8, 5], [8, 7], [8, 8],
      [7, 8], [5, 8], [4, 8], [3, 8], [2, 8], [1, 8], [0, 8],
    ];
    for (var i = 0; i < 15; i++) {
      var bit = (bits >>> (14 - i)) & 1;
      mat[coordsA[i][0]][coordsA[i][1]] = bit;
    }
    for (var j = 0; j < 7; j++) {
      mat[size - 1 - j][8] = (bits >>> (14 - j)) & 1;
    }
    for (var k = 7; k < 15; k++) {
      mat[8][size - 15 + k] = (bits >>> (14 - k)) & 1;
    }
  }

  function writeVersion(mat, isFunc, version) {
    var info = VERSION_INFO[version];
    if (!info) return;
    var size = mat.length;
    for (var i = 0; i < 18; i++) {
      var bit = (info >>> i) & 1;
      var a = size - 11 + (i % 3);
      var b = Math.floor(i / 3);
      mat[b][a] = bit;
      isFunc[b][a] = 1;
      mat[a][b] = bit;
      isFunc[a][b] = 1;
    }
  }

  function placeData(mat, isFunc, stream) {
    var size = mat.length;
    var bitIdx = 0;
    var totalBits = stream.length * 8;
    var upward = true;
    for (var col = size - 1; col >= 1; col -= 2) {
      if (col === 6) col--;
      for (var step = 0; step < size; step++) {
        var r = upward ? size - 1 - step : step;
        for (var dx = 0; dx < 2; dx++) {
          var c = col - dx;
          if (isFunc[r][c]) continue;
          var bit = 0;
          if (bitIdx < totalBits) {
            bit = (stream[bitIdx >>> 3] >>> (7 - (bitIdx & 7))) & 1;
            bitIdx++;
          }
          mat[r][c] = bit;
        }
      }
      upward = !upward;
    }
  }

  function maskBit(mask, r, c) {
    switch (mask) {
      case 0: return (r + c) % 2 === 0;
      case 1: return r % 2 === 0;
      case 2: return c % 3 === 0;
      case 3: return (r + c) % 3 === 0;
      case 4: return (Math.floor(r / 2) + Math.floor(c / 3)) % 2 === 0;
      case 5: return ((r * c) % 2) + ((r * c) % 3) === 0;
      case 6: return (((r * c) % 2) + ((r * c) % 3)) % 2 === 0;
      default: return (((r + c) % 2) + ((r * c) % 3)) % 2 === 0;
    }
  }

  function penaltyScore(mat) {
    var size = mat.length;
    var score = 0;
    // Rule 1: adjacent runs in rows & columns
    for (var r = 0; r < size; r++) {
      var run = 1;
      for (var c = 1; c < size; c++) {
        if (mat[r][c] === mat[r][c - 1]) run++;
        else {
          if (run >= 5) score += 3 + (run - 5);
          run = 1;
        }
      }
      if (run >= 5) score += 3 + (run - 5);
    }
    for (var c2 = 0; c2 < size; c2++) {
      var run2 = 1;
      for (var r2 = 1; r2 < size; r2++) {
        if (mat[r2][c2] === mat[r2 - 1][c2]) run2++;
        else {
          if (run2 >= 5) score += 3 + (run2 - 5);
          run2 = 1;
        }
      }
      if (run2 >= 5) score += 3 + (run2 - 5);
    }
    // Rule 2: 2x2 blocks
    for (var r3 = 0; r3 < size - 1; r3++) {
      for (var c3 = 0; c3 < size - 1; c3++) {
        var v = mat[r3][c3];
        if (v === mat[r3][c3 + 1] && v === mat[r3 + 1][c3] && v === mat[r3 + 1][c3 + 1]) {
          score += 3;
        }
      }
    }
    // Rule 4: dark ratio balance
    var dark = 0;
    for (var r4 = 0; r4 < size; r4++) {
      for (var c4 = 0; c4 < size; c4++) dark += mat[r4][c4];
    }
    var pct = (dark * 100) / (size * size);
    score += Math.floor(Math.abs(pct - 50) / 5) * 10;
    return score;
  }

  function encode(text) {
    var bytes = encodeUTF8(String(text));
    var spec = selectVersion(bytes.length);
    var size = spec.v * 4 + 17;
    var codewords = buildDataCodewords(bytes, spec);
    var stream = interleaveBlocks(codewords, spec);

    var base = createMatrix(size);
    var isFunc = createMatrix(size);
    for (var r = 0; r < size; r++) isFunc[r].fill(0);

    placeFinder(base, isFunc, 0, 0);
    placeFinder(base, isFunc, 0, size - 7);
    placeFinder(base, isFunc, size - 7, 0);

    // Timing patterns
    for (var i = 8; i < size - 8; i++) {
      var dark = i % 2 === 0 ? 1 : 0;
      if (!isFunc[6][i]) { base[6][i] = dark; isFunc[6][i] = 1; }
      if (!isFunc[i][6]) { base[i][6] = dark; isFunc[i][6] = 1; }
    }

    // Alignment patterns
    var ac = spec.align;
    for (var ai = 0; ai < ac.length; ai++) {
      for (var aj = 0; aj < ac.length; aj++) {
        if ((ai === 0 && aj === 0) ||
            (ai === 0 && aj === ac.length - 1) ||
            (ai === ac.length - 1 && aj === 0)) continue;
        placeAlignment(base, isFunc, ac[ai], ac[aj]);
      }
    }

    reserveFormat(base, isFunc);
    writeVersion(base, isFunc, spec.v);
    placeData(base, isFunc, stream);

    var bestMat = null;
    var bestScore = Infinity;
    for (var mask = 0; mask < 8; mask++) {
      var cand = base.map(function (row) { return new Int8Array(row); });
      for (var mr = 0; mr < size; mr++) {
        for (var mc = 0; mc < size; mc++) {
          if (!isFunc[mr][mc] && maskBit(mask, mr, mc)) {
            cand[mr][mc] ^= 1;
          }
        }
      }
      writeFormat(cand, mask);
      var sc = penaltyScore(cand);
      if (sc < bestScore) {
        bestScore = sc;
        bestMat = cand;
      }
    }

    return {
      version: spec.v,
      size: size,
      modules: bestMat.map(function (row) { return Array.from(row); }),
    };
  }

  function toSVG(text, opts) {
    opts = opts || {};
    var margin = opts.margin != null ? opts.margin : 3;
    var fg = opts.fg || '#13261B';
    var bg = opts.bg || '#F7F1E3';
    var qr = encode(text);
    var total = qr.size + margin * 2;
    var d = [];
    for (var r = 0; r < qr.size; r++) {
      for (var c = 0; c < qr.size; c++) {
        if (qr.modules[r][c]) {
          d.push('M' + (c + margin) + ',' + (r + margin) + 'h1v1h-1z');
        }
      }
    }
    return (
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ' + total + ' ' + total +
      '" shape-rendering="crispEdges" role="img" aria-label="Quiet Gram pairing QR code">' +
      '<rect width="' + total + '" height="' + total + '" fill="' + bg + '"/>' +
      '<path d="' + d.join('') + '" fill="' + fg + '"/>' +
      '</svg>'
    );
  }

  var api = { encode: encode, toSVG: toSVG, rsComputeEC: rsComputeEC };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  root.QuietGramQR = api;
})(typeof window !== 'undefined' ? window : globalThis);
