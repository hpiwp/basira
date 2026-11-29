import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;
import 'cloud_asr.dart';
import 'speaker.dart';

class Asr {
  static const _files = {
    'encoder.int8.onnx': 'base-encoder.int8.onnx',
    'decoder.int8.onnx': 'base-decoder.int8.onnx',
    'tokens.txt': 'base-tokens.txt',
  };
  static const _base =
      'https://huggingface.co/csukuangfj/sherpa-onnx-whisper-base/resolve/main';

  static const _minSizes = {
    'encoder.int8.onnx': 50 * 1024 * 1024,
    'decoder.int8.onnx': 5 * 1024 * 1024,
    'tokens.txt': 100 * 1024,
  };

  static sherpa.OfflineRecognizer? _rec;
  static bool _loading = false;

  static Future<Directory> _modelDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final d = Directory('${docs.path}/whisper_ar_base');
    await d.create(recursive: true);
    return d;
  }

  static Future<void> _download(Directory dir) async {
    final client = http.Client();
    try {
      for (final e in _files.entries) {
        final dest = File('${dir.path}/${e.key}');
        final minSize = _minSizes[e.key] ?? 1000;
        if (await dest.exists() && await dest.length() >= minSize) continue;
        debugPrint('ASR: downloading ${e.key}');
        final tmpFile = File('${dest.path}.tmp');
        final req = http.Request('GET', Uri.parse('$_base/${e.value}'));
        final resp = await client.send(req);
        if (resp.statusCode != 200) {
          throw Exception('download failed ${resp.statusCode}');
        }
        final sink = tmpFile.openWrite();
        await for (final chunk in resp.stream) {
          sink.add(chunk);
        }
        await sink.flush();
        await sink.close();
        if (await tmpFile.length() >= minSize) {
          if (await dest.exists()) await dest.delete();
          await tmpFile.rename(dest.path);
        } else {
          if (await tmpFile.exists()) await tmpFile.delete();
          throw Exception('download incomplete');
        }
      }
    } finally {
      client.close();
    }
  }

  static Future<bool> _stillMissing(Directory dir) async {
    for (final e in _files.entries) {
      final f = File('${dir.path}/${e.key}');
      final minSize = _minSizes[e.key] ?? 1000;
      if (!await f.exists() || await f.length() < minSize) return true;
    }
    return false;
  }

  static Future<void> _installFromAssets(Directory dir) async {
    try {
      for (final e in _files.entries) {
        final dest = File('${dir.path}/${e.key}');
        final minSize = _minSizes[e.key] ?? 1000;
        if (await dest.exists() && await dest.length() >= minSize) continue;
        debugPrint('ASR: copying ${e.key} from assets');
        final data = await rootBundle.load('assets/models/${e.key}');
        final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
        await dest.writeAsBytes(bytes, flush: true);
      }
    } catch (e) {
      debugPrint('ASR: asset copy failed $e');
    }
  }

  static Future<bool> _ensureModel() async {
    if (_rec != null) return true;
    if (_loading) return false;
    _loading = true;
    try {
      final dir = await _modelDir();
      var missing = false;
      for (final e in _files.entries) {
        final f = File('${dir.path}/${e.key}');
        final minSize = _minSizes[e.key] ?? 1000;
        if (!await f.exists() || await f.length() < minSize) missing = true;
      }
      if (missing) {
        unawaited(Speaker.I.say('جاري تجهيز محرك الصوت العربي'));
        await _installFromAssets(dir);
        if (await _stillMissing(dir)) {
          await _download(dir);
        }
        unawaited(Speaker.I.say('خلص التجهيز'));
      }
      sherpa.initBindings();
      debugPrint('ASR: creating recognizer');
      final model = sherpa.OfflineModelConfig(
        whisper: sherpa.OfflineWhisperModelConfig(
          encoder: '${dir.path}/encoder.int8.onnx',
          decoder: '${dir.path}/decoder.int8.onnx',
          language: 'ar',
          task: 'transcribe',
        ),
        tokens: '${dir.path}/tokens.txt',
        modelType: 'whisper',
        numThreads: 4,
        debug: true,
      );
      _rec = sherpa.OfflineRecognizer(
        sherpa.OfflineRecognizerConfig(model: model),
      );
      debugPrint('ASR: recognizer ready');
      return true;
    } catch (e) {
      debugPrint('ASR: init failed $e');
      return false;
    } finally {
      _loading = false;
    }
  }

  static Float32List _wavToFloat32(Uint8List bytes) {
    final bd = ByteData.sublistView(bytes);
    var offset = 12;
    var dataOffset = -1;
    var dataSize = 0;
    while (offset + 8 <= bytes.length) {
      final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
      final size = bd.getUint32(offset + 4, Endian.little);
      if (id == 'data') {
        dataOffset = offset + 8;
        dataSize = size;
        break;
      }
      offset += 8 + size + (size & 1);
    }
    if (dataOffset < 0 || dataSize < 2) return Float32List(0);
    final n = dataSize ~/ 2;
    final out = Float32List(n);
    for (var i = 0; i < n; i++) {
      out[i] = bd.getInt16(dataOffset + i * 2, Endian.little) / 32768.0;
    }
    return out;
  }

  static Float32List _trimSilence(Float32List samples) {
    const frame = 512;
    const hop = 256;
    var peak = 0.0;
    final energies = <double>[];
    for (var off = 0; off + frame <= samples.length; off += hop) {
      var sum = 0.0;
      for (var i = off; i < off + frame; i++) {
        sum += samples[i] * samples[i];
      }
      final e = sum / frame;
      energies.add(e);
      if (e > peak) peak = e;
    }
    if (energies.isEmpty) return Float32List(0);
    if (peak < 0.0002) return Float32List(0);
    final sorted = List<double>.from(energies)..sort();
    final median = sorted[sorted.length ~/ 2];
    final thresh = (median * 8 > 0.0001 ? median * 8 : 0.0001);
    var first = -1;
    var last = -1;
    for (var i = 0; i < energies.length; i++) {
      if (energies[i] > thresh) {
        if (first < 0) first = i;
        last = i;
      }
    }
    if (first < 0) return Float32List(0);
    final padFrames = (0.4 * 16000 / hop).round();
    final startSample = ((first - padFrames) * hop).clamp(0, samples.length);
    final endSample =
        ((last + 1 + padFrames) * hop + frame).clamp(0, samples.length);
    if (endSample - startSample < 8000) return Float32List(0);
    return Float32List.sublistView(samples, startSample, endSample);
  }

  static Future<String?> listenOnce() async {
    final sw = Stopwatch()..start();
    sherpa.OfflineStream? st;
    AudioRecorder? recorder;
    try {
      recorder = AudioRecorder();
      if (!await recorder.hasPermission()) {
        await Speaker.I.say('أحتاج إذن المايكروفون');
        return null;
      }
      final config = RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
      );
      final tmp = await getTemporaryDirectory();
      final path =
          '${tmp.path}/asr_${DateTime.now().millisecondsSinceEpoch}.wav';
      debugPrint('ASR: starting mic recording');
      await recorder.start(config, path: path);

      var speechSeen = false;
      var silenceTicks = 0;
      var ticks = 0;
      final done = Completer<void>();
      final ampSub = recorder
          .onAmplitudeChanged(const Duration(milliseconds: 300))
          .listen((amp) {
        if (done.isCompleted) return;
        ticks++;
        final db = amp.current;
        if (db > -45) {
          speechSeen = true;
          silenceTicks = 0;
        } else if (speechSeen) {
          silenceTicks++;
        }
        if ((speechSeen && silenceTicks >= 5) || ticks >= 40) {
          done.complete();
        }
      }, onError: (_) {});
      await Future.any([
        done.future,
        Future.delayed(const Duration(seconds: 13)),
      ]);
      await ampSub.cancel();
      final outPath = await recorder.stop();
      debugPrint('ASR: recording stopped -> $outPath (${sw.elapsedMilliseconds}ms)');
      final file = File(outPath ?? path);
      if (!await file.exists()) return '';
      final bytes = await file.readAsBytes();
      final wave = _trimSilence(_wavToFloat32(bytes));
      debugPrint('ASR: wav -> ${wave.length} samples');
      if (!speechSeen || wave.length < 16000) {
        return '';
      }
      final cloud = await CloudAsr.transcribe(file);
      if (cloud != null) {
        try {
          await file.delete();
        } catch (_) {}
        return cloud;
      }
      if (!await _ensureModel()) {
        await Speaker.I.say('تعذر تشغيل محرك الصوت على هذا الجهاز');
        return null;
      }
      unawaited(Speaker.I.say('سمعتك، ثواني عم فرّز الكلام'));
      st = _rec!.createStream();
      st.acceptWaveform(samples: wave, sampleRate: 16000);
      _rec!.decode(st);
      var text = _rec!.getResult(st).text.trim();
      st.free();
      st = null;
      final words = text.split(RegExp(r'\s+'));
      final counts = <String, int>{};
      for (final w in words) {
        counts[w] = (counts[w] ?? 0) + 1;
      }
      final maxRep = counts.values.fold(0, (a, b) => a > b ? a : b);
      if (maxRep > 5 || text.isEmpty) text = '';
      debugPrint('ASR: decoded "$text" in ${sw.elapsedMilliseconds}ms');
      try {
        await file.delete();
      } catch (_) {}
      return text;
    } catch (e, s) {
      debugPrint('ASR: error $e\n$s');
      return null;
    } finally {
      try {
        await recorder?.stop();
      } catch (_) {}
      try {
        st?.free();
      } catch (_) {}
    }
  }
}
