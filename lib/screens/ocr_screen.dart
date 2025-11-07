// lib/screens/ocr_screen.dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/image_picker.dart';
import '../services/ocr_api.dart';

class OCRScreen extends StatefulWidget {
  const OCRScreen({super.key});

  @override
  State<OCRScreen> createState() => _OCRScreenState();
}

class _OCRScreenState extends State<OCRScreen> {
  final ImagePickerService _imagePickerService = ImagePickerService();
  final OcrApiService _ocrService = OcrApiService();

  bool _isLoading = false;
  File? _selectedImage;

  Future<void> _pickImage(ImageSource source) async {
    final file =
        source == ImageSource.gallery
            ? await _imagePickerService.pickImageFromGallery()
            : await _imagePickerService.pickImageFromCamera();
    if (file != null) {
      setState(() => _selectedImage = file);
    }
  }

  Future<void> _generateContent() async {
    if (_selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an image first')),
      );
      return;
    }

    setState(() => _isLoading = true);

    const String predefinedPrompt = """
    Ekstrak informasi dari struk ke dalam format JSON berikut:
    ```json
    {
      "nama_struk": "Ringkasan pembelian 1-3 kata",
      "tanggal_waktu": "DD-MM-YYYY HH:MM",
      "items": [
        { "nama": "nama item", "harga": harga_integer }
      ],
      "diskon": total_diskon_integer,
      "total_harga": total_akhir_integer
    }
    ```

    **Panduan:**
    *   **`nama_struk`**: Analisis item lalu buat ringkasan pembelian 1-3 kata (contoh: "Belanja Minuman & Snack", "Kebutuhan Dapur").
    *   **`tanggal_waktu`**: Ubah ke format `DD-MM-YYYY HH:MM`.
    *   **`items`**: Harga adalah total (kuantitas x harga satuan). Abaikan item yang di-`CANCEL`.
    *   **`diskon`**: Jumlahkan semua voucher.
    *   **`total_harga`**: `HARGA JUAL` dikurangi `diskon`.
    *   Semua nilai harga dan diskon harus berupa **integer**.
    """;

    try {
      final resultText = await _ocrService.generateContent(
        promptText: predefinedPrompt,
        imageFile: _selectedImage,
      );

      Map<String, dynamic>? parsedJson;
      try {
        // Regex untuk menemukan blok JSON, berfungsi dengan atau tanpa markdown ```json
        final jsonMatch =
            RegExp(
              r'```json\s*(\{[\s\S]*?\})\s*```|(\{[\s\S]*\})',
            ).firstMatch(resultText)?.group(1) ??
            RegExp(r'\{[\s\S]*\}').firstMatch(resultText)?.group(0);

        if (jsonMatch != null) {
          // Bersihkan string sebelum parsing
          final cleanedJsonString =
              jsonMatch
                  .replaceAll(r'```json', '')
                  .replaceAll(r'```', '')
                  .trim();
          parsedJson = json.decode(cleanedJsonString) as Map<String, dynamic>;
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Could not find billing details in the scan.'),
                backgroundColor: Colors.orange,
              ),
            );
          }
        }
      } catch (e) {
        debugPrint("Failed to parse JSON from OCR: $e");
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error parsing scanned details: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }

      if (mounted) {
        // Kirim seluruh objek JSON yang sudah di-parse ke halaman form
        // Objek ini bisa null jika parsing gagal
        Navigator.pushReplacementNamed(
          context,
          '/form-billing',
          arguments: parsedJson,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error during OCR process: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Receipt')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_selectedImage == null)
              const Center(
                child: Text(
                  'Select an image to start.',
                  style: TextStyle(fontSize: 18, color: Colors.grey),
                ),
              )
            else
              Container(
                height: 300,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(_selectedImage!, fit: BoxFit.contain),
                ),
              ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () => _pickImage(ImageSource.gallery),
              icon: const Icon(Icons.photo_library),
              label: const Text('Pick from Gallery'),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () => _pickImage(ImageSource.camera),
              icon: const Icon(Icons.camera_alt),
              label: const Text('Take a Photo'),
            ),
            const SizedBox(height: 24),
            if (_selectedImage != null)
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                onPressed: _isLoading ? null : _generateContent,
                child:
                    _isLoading
                        ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 3,
                          ),
                        )
                        : const Text(
                          'Start Scan',
                          style: TextStyle(fontSize: 16),
                        ),
              ),
          ],
        ),
      ),
    );
  }
}
