import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:shimmer/shimmer.dart';
import 'package:hipro_app/core/network/api_client.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../config/constants/app_constants.dart';
import '../../../core/services/hipro_payment_service.dart';
import '../../../core/services/pending_payment_store.dart';
import '../../../core/session/user_session.dart';
import '../../../main.dart';
import '../../auth/screens/login_screen.dart';
import '../../navigation/main_nav_screen.dart';
import '../models/service_model.dart';
import '../widgets/inspection_intro.dart';
import 'inspection_success_screen.dart';

class CreateInspectionScreen extends StatefulWidget {
  const CreateInspectionScreen({
    super.key,
    this.preselectedService,
    this.preselectedSubService,
  });
  final ServiceItem? preselectedService;
  final SubService? preselectedSubService;
  @override
  State<CreateInspectionScreen> createState() => _CreateInspectionScreenState();
}

class _CreateInspectionScreenState extends State<CreateInspectionScreen> {
  int _currentStep = 1;
  final _issueKey = GlobalKey();

  void _startInspection() {
    final target = _issueKey.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 320), curve: Curves.easeOut);
    }
  }

  void _signInForInspection() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }
  bool _isLoadingData = true;

  // ImageKit upload state
  static const int _maxPhotos = 6;
  final ImagePicker _picker = ImagePicker();
  final List<String> _uploadPhotoUrls = [];
  final List<String> _uploadVideoUrls = [];
  bool _isUploadingImage = false;
  bool _isUploadingVideo = false;
  String _uploadStatusText = 'Uploading...';

  // Dynamic Lists loaded from backend
  List<String> _categories = [];
  Map<String, List<String>> _subServices = {};
  Map<String, String> _categoryIcons = {};
  Map<String, String> _subServiceIcons = {};

  // Form Fields
  String? _selectedCategory;
  String? _selectedSubService;
  final TextEditingController _descriptionController = TextEditingController();
  String _propertyType = 'Residential Villa';
  final TextEditingController _areaController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  late final TextEditingController _cityController;
  String _preferredTime = 'Morning (09:00 AM - 12:00 PM)';
  DateTime _preferredDate = DateTime.now().add(const Duration(days: 1));

  // Inspection payment state
  final HiproPaymentService _paymentService = HiproPaymentService();
  List<String> _supportedCities = [];
  final Map<String, double> _subServiceFees = {};
  final Map<String, String> _subServiceIds = {};

  String get _subServiceSelectionKey =>
      '${(_selectedCategory ?? '').trim()}::${(_selectedSubService ?? '').trim()}';

  String? get _selectedSubServiceId {
    final id = _subServiceIds[_subServiceSelectionKey];
    if (id != null && id.isNotEmpty) return id;
    final preselected = widget.preselectedSubService;
    if (preselected != null &&
        preselected.name.trim() == (_selectedSubService ?? '').trim() &&
        widget.preselectedService?.name.trim() ==
            (_selectedCategory ?? '').trim() &&
        preselected.id.isNotEmpty) {
      return preselected.id;
    }
    return null;
  }

  /// Mirrors the backend `computeSubServiceAmount`: the visiting charge plus
  /// every non-free additional charge configured on the sub-service. The
  /// server charges this exact figure, so anything less would make the
  /// customer pay more than the app displayed.
  double get _selectedInspectionFee {
    final fee = _subServiceFees[_subServiceSelectionKey];
    if (fee != null) return fee;
    final preselected = widget.preselectedSubService;
    if (preselected != null &&
        preselected.name.trim() == (_selectedSubService ?? '').trim() &&
        widget.preselectedService?.name.trim() ==
            (_selectedCategory ?? '').trim()) {
      return preselected.totalAmount;
    }
    return SubService.parseVisitingCharge(null);
  }

  @override
  void initState() {
    super.initState();
    final currentCity = UserSession().selectedCity;
    _cityController = TextEditingController(
      text: (currentCity.isNotEmpty && currentCity.toLowerCase() != 'all') ? currentCity : '',
    );
    if (widget.preselectedService != null) {
      final sName = widget.preselectedService!.name.trim();
      _selectedCategory = sName;
      _categoryIcons[sName] = ServiceImageResolver.resolve(
        sName,
        widget.preselectedService!.imageUrl,
      );
    }
    if (widget.preselectedSubService != null) {
      final subName = widget.preselectedSubService!.name.trim();
      _selectedSubService = subName;
      if (widget.preselectedSubService!.image != null &&
          widget.preselectedSubService!.image!.isNotEmpty) {
        _subServiceIcons[subName] = widget.preselectedSubService!.image!.trim();
      }
    }
    _loadBackendServices();
    _loadSupportedCities();
  }

  /// Operational cities from the backend City master. The request route
  /// rejects a city that has no master row, so the app must only offer the
  /// real ones.
  Future<void> _loadSupportedCities() async {
    try {
      final response = await ApiClient().dio.get('/services/cities');
      final raw = response.data is Map ? response.data['cities'] : null;
      if (raw is! List) return;
      final names = raw
          .map((e) => (e is Map ? (e['name'] ?? '').toString().trim() : e.toString().trim()))
          .where((n) => n.isNotEmpty)
          .toList();
      if (!mounted || names.isEmpty) return;
      setState(() => _supportedCities = names);
    } catch (e) {
      debugPrint('Could not load operational cities: $e');
    }
  }

  /// Matches the entered city against the City master. The field accepts
  /// "City, State, Pincode", but the backend matches on the city name only.
  String? _canonicalCity(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return null;
    final firstPart = cleaned.split(',').first.trim();
    if (firstPart.isEmpty) return null;
    if (_supportedCities.isEmpty) return firstPart;
    for (final c in _supportedCities) {
      if (c.toLowerCase() == firstPart.toLowerCase()) return c;
    }
    return null;
  }

  Future<void> _loadBackendServices() async {
    try {
      // The catalogue must be city scoped: the backend rejects a sub-service
      // that is not offered in the request city, and that rejection happens
      // after the customer has already paid.
      final requestedCity = _cityController.text.trim();
      final response = await ApiClient().dio.get(
        '/services',
        queryParameters: {
          if (requestedCity.isNotEmpty) 'city': requestedCity,
        },
      );
      final dynamic list = response.data['services'] ?? response.data['data'] ?? response.data;
      if (list is List && list.isNotEmpty) {
        final Map<String, List<String>> tempSub = {};
        final List<String> tempCats = [];
        final Map<String, String> tempIcons = {};
        final Map<String, String> tempSubImages = {};
        final Map<String, double> tempFees = {};
        final Map<String, String> tempSubIds = {};

        for (var item in list) {
          final catName = ((item['name'] as String?) ?? '').trim();
          if (catName.isEmpty) continue;
          tempCats.add(catName);
          final iconUrl = (item['imageUrl'] ?? item['iconImage'] ?? item['icon'] ?? '').toString().trim();
          tempIcons[catName] = iconUrl;

          final rawSubs = (item['subServices'] as List<dynamic>?);
          final List<String> subList = [];
          if (rawSubs != null && rawSubs.isNotEmpty) {
            for (var s in rawSubs) {
              final getQuoteEnabled = s['getQuoteEnabled'] != false && s['isActive'] != false;
              if (!getQuoteEnabled) continue;
              final subTitle = (s['titleEn'] ?? s['name'] ?? '').toString().trim();
              if (subTitle.isEmpty) continue;
              subList.add(subTitle);
              final subImg = (s['image'] ?? s['imageUrl'] ?? iconUrl).toString().trim();
              if (subImg.isNotEmpty) {
                tempSubImages[subTitle] = subImg;
              }
              final key = '$catName::$subTitle';
              // Parse through the shared model so the fee matches the
              // server-side computation exactly (visiting charge + charges).
              final parsedSub = SubService.fromJson(
                Map<String, dynamic>.from(s as Map),
              );
              tempFees[key] = parsedSub.totalAmount;
              final subId = (s['id'] ?? '').toString().trim();
              if (subId.isNotEmpty) {
                tempSubIds[key] = subId;
              }
            }
          }

          tempSub[catName] = subList;
        }

        if (widget.preselectedService != null) {
          final sName = widget.preselectedService!.name.trim();
          tempIcons[sName] = ServiceImageResolver.resolve(
            sName,
            widget.preselectedService!.imageUrl,
          );
        }
        if (widget.preselectedSubService != null &&
            widget.preselectedSubService!.image != null &&
            widget.preselectedSubService!.image!.isNotEmpty) {
          tempSubImages[widget.preselectedSubService!.name.trim()] =
              widget.preselectedSubService!.image!.trim();
        }
        if (widget.preselectedService != null &&
            widget.preselectedSubService != null) {
          final preselectedKey =
              '${widget.preselectedService!.name.trim()}::${widget.preselectedSubService!.name.trim()}';
          tempFees[preselectedKey] = widget.preselectedSubService!.totalAmount;
          if (widget.preselectedSubService!.id.isNotEmpty) {
            tempSubIds[preselectedKey] = widget.preselectedSubService!.id;
          }
        }

        if (mounted) {
          setState(() {
            _categories = tempCats.toSet().toList();
            _subServices = tempSub;
            _categoryIcons = tempIcons;
            _subServiceIcons = tempSubImages;
            _subServiceFees
              ..clear()
              ..addAll(tempFees);
            _subServiceIds
              ..clear()
              ..addAll(tempSubIds);

            if (widget.preselectedService != null &&
                tempCats.contains(widget.preselectedService!.name.trim())) {
              _selectedCategory = widget.preselectedService!.name.trim();
            } else if (_selectedCategory == null || !_categories.contains(_selectedCategory)) {
              _selectedCategory = _categories.isNotEmpty ? _categories.first : null;
            }
            if (_selectedCategory != null) {
              final initialSubs = tempSub[_selectedCategory];
              if (widget.preselectedSubService != null &&
                  initialSubs != null &&
                  initialSubs.contains(widget.preselectedSubService!.name.trim())) {
                _selectedSubService = widget.preselectedSubService!.name.trim();
              } else {
                _selectedSubService = (initialSubs != null && initialSubs.isNotEmpty)
                    ? initialSubs.first
                    : null;
              }
            } else {
              _selectedSubService = null;
            }

            _isLoadingData = false;
          });
        }
      } else {
        //  _applyFallbackCategories();
        if (mounted) setState(() => _isLoadingData = false);
      }   
    } catch (e) {
      if (mounted) setState(() => _isLoadingData = false);
    }
  }

  Future<bool> _requestMediaPermissions({required bool isVideo, required ImageSource source}) async {
    if (source == ImageSource.camera) {
      try {
        final cameraStatus = await Permission.camera.request();
        if (cameraStatus.isPermanentlyDenied) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('Camera permission is disabled. Please enable it in Settings.'),
                action: SnackBarAction(
                  label: 'Settings',
                  onPressed: () => openAppSettings(),
                ),
              ),
            );
          }
          return false;
        }

        if (!cameraStatus.isGranted) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('Camera permission is required to capture photos.'),
                action: SnackBarAction(
                  label: 'Settings',
                  onPressed: () => openAppSettings(),
                ),
              ),
            );
          }
          return false;
        }

        if (isVideo) {
          final micStatus = await Permission.microphone.request();
          if (!micStatus.isGranted) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Microphone permission is required for video recording.'),
                  action: SnackBarAction(
                    label: 'Settings',
                    onPressed: () => openAppSettings(),
                  ),
                ),
              );
            }
            return false;
          }
        }
      } catch (e) {
        debugPrint('Media permission check error: $e');
        // Let image_picker attempt its native intent as fallback
      }
    }
    return true;
  }

  Future<bool> _uploadSingleImage(XFile file) async {
    try {
      final fileName = file.name.isNotEmpty 
          ? file.name 
          : 'inspection_${DateTime.now().millisecondsSinceEpoch}.jpg';

      final lowerName = fileName.toLowerCase();
      final subType = lowerName.endsWith('.png')
          ? 'png'
          : lowerName.endsWith('.webp')
              ? 'webp'
              : lowerName.endsWith('.gif')
                  ? 'gif'
                  : 'jpeg';

      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          file.path,
          filename: fileName,
          contentType: DioMediaType('image', subType),
        ),
        'folder': '/inspections',
      });

      final response = await ApiClient().dio.post(
        '/upload',
        data: formData,
        options: Options(
          sendTimeout: const Duration(minutes: 5),
          receiveTimeout: const Duration(minutes: 5),
        ),
      );

      if (response.statusCode == 200 && response.data != null && response.data['data'] != null) {
        final String? cloudUrl = response.data['data']['url'];
        if (cloudUrl != null && cloudUrl.isNotEmpty) {
          if (mounted) {
            setState(() {
              _uploadPhotoUrls.add(cloudUrl);
            });
          }
          return true;
        }
      }
      return false;
    } catch (e) {
      debugPrint('Image upload error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Photo upload failed. Please try another photo or check your connection.'),
          ),
        );
      }
      return false;
    }
  }

  Future<void> _uploadMultipleImageFiles(List<XFile> files) async {
    if (files.isEmpty) return;
    setState(() {
      _isUploadingImage = true;
      _uploadStatusText = files.length > 1 ? 'Uploading 1 of ${files.length}...' : 'Uploading...';
    });

    int uploadedCount = 0;
    try {
      for (int i = 0; i < files.length; i++) {
        if (_uploadPhotoUrls.length >= _maxPhotos) break;
        if (files.length > 1 && mounted) {
          setState(() {
            _uploadStatusText = 'Uploading ${i + 1} of ${files.length}...';
          });
        }
        final success = await _uploadSingleImage(files[i]);
        if (success) uploadedCount++;
      }
      if (mounted && uploadedCount > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              uploadedCount == 1
                  ? 'Photo uploaded successfully!'
                  : '$uploadedCount photos uploaded successfully!',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingImage = false;
          _uploadStatusText = 'Uploading...';
        });
      }
    }
  }

  Future<void> _uploadVideoFile(XFile video) async {
    setState(() => _isUploadingVideo = true);
    try {
      final fileName = video.name.isNotEmpty
          ? video.name
          : 'video_${DateTime.now().millisecondsSinceEpoch}.mp4';

      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          video.path,
          filename: fileName,
        ),
        'folder': '/inspections/videos',
      });

      final response = await ApiClient().dio.post(
        '/upload',
        data: formData,
        options: Options(
          sendTimeout: const Duration(minutes: 5),
          receiveTimeout: const Duration(minutes: 5),
        ),
      );

      if (response.statusCode == 200 && response.data != null && response.data['data'] != null) {
        final String? videoUrl = response.data['data']['url'];
        if (videoUrl != null && videoUrl.isNotEmpty) {
          setState(() {
            _uploadVideoUrls.add(videoUrl);
          });

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Video uploaded successfully!')),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload Failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploadingVideo = false);
      }
    }
  }

  Future<void> _pickAndUploadImage({ImageSource source = ImageSource.gallery}) async {
    final remainingSlots = _maxPhotos - _uploadPhotoUrls.length;
    if (remainingSlots <= 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You have already added the maximum of 6 photos.')),
        );
      }
      return;
    }

    try {
      final hasPermission = await _requestMediaPermissions(isVideo: false, source: source);
      if (!hasPermission) return;

      if (source == ImageSource.gallery) {
        final List<XFile> files = await _picker.pickMultiImage(
          limit: remainingSlots,
          maxWidth: 1920,
          maxHeight: 1920,
          imageQuality: 80,
        );

        if (files.isEmpty) return;

        final filesToUpload = files.take(remainingSlots).toList();
        if (files.length > remainingSlots && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Selected first $remainingSlots photo(s) to stay within the 6-photo limit.')),
          );
        }
        await _uploadMultipleImageFiles(filesToUpload);
      } else {
        final XFile? file = await _picker.pickImage(
          source: ImageSource.camera,
          maxWidth: 1920,
          maxHeight: 1920,
          imageQuality: 80,
          preferredCameraDevice: CameraDevice.rear,
        );
        if (file == null) return;
        await _uploadMultipleImageFiles([file]);
      }
    } catch (e) {
      debugPrint('Camera/Gallery pickImage error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Camera/Gallery error: $e')),
        );
      }
    }
  }

  Future<void> _recordAndUploadVideo({ImageSource source = ImageSource.camera}) async {
    try {
      final hasPermission = await _requestMediaPermissions(isVideo: true, source: source);
      if (!hasPermission) return;

      final XFile? video = await _picker.pickVideo(
        source: source,
        maxDuration: const Duration(seconds: 60),
        preferredCameraDevice: CameraDevice.rear,
      );
      if (video == null) return;
      await _uploadVideoFile(video);
    } catch (e) {
      debugPrint('Video record/pick error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Video recording error: $e')),
        );
      }
    }
  }

  void _showMediaSourceSheet({required bool isVideo}) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isVideo
                      ? 'Add Video Evidence'
                      : 'Add Photo Evidence (${_uploadPhotoUrls.length}/$_maxPhotos)',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1864E8).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isVideo ? Icons.videocam_rounded : Icons.camera_alt_rounded,
                      color: const Color(0xFF1864E8),
                    ),
                  ),
                  title: Text(isVideo ? 'Record Video (Camera)' : 'Take Photo (Camera)'),
                  subtitle: Text(isVideo
                      ? 'Up to 60 seconds rear camera'
                      : _uploadPhotoUrls.length >= _maxPhotos
                          ? 'Max $_maxPhotos photos already added'
                          : 'Capture single photo using camera'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    if (isVideo) {
                      _recordAndUploadVideo(source: ImageSource.camera);
                    } else {
                      _pickAndUploadImage(source: ImageSource.camera);
                    }
                  },
                ),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1864E8).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isVideo ? Icons.video_library_rounded : Icons.photo_library_rounded,
                      color: const Color(0xFF1864E8),
                    ),
                  ),
                  title: Text(isVideo
                      ? 'Choose Video from Gallery'
                      : 'Choose Photos from Gallery (Multi-select)'),
                  subtitle: Text(isVideo
                      ? 'Select existing file from device'
                      : 'Select multiple photos at once (up to ${_maxPhotos - _uploadPhotoUrls.length} more)'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    if (isVideo) {
                      _recordAndUploadVideo(source: ImageSource.gallery);
                    } else {
                      _pickAndUploadImage(source: ImageSource.gallery);
                    }
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _paymentService.dispose();
    _descriptionController.dispose();
    _areaController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  bool _isSubmitting = false;

  // Set once the gateway has captured the money, so the flow can only retry
  // writing the request record and never charge the customer twice.
  bool _paymentCaptured = false;
  PendingPayment? _pendingPayment;

  /// The amount the server computed for this order. It is the authoritative
  /// figure the gateway will debit.
  double? _serverInspectionFee;

  void _onNext() async {
    if (_currentStep < 4) {
      if (_currentStep == 2) {
        if (_addressController.text.trim().isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please enter your site address to continue.')),
          );
          return;
        }
        if (_cityController.text.trim().isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please enter your city to continue.')),
          );
          return;
        }
      }
      if (_currentStep == 3 && (_isUploadingImage || _isUploadingVideo)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please wait for photos/videos to finish uploading.')),
        );
        return;
      }
      setState(() => _currentStep++);
      return;
    }

    await _startInspectionPayment();
  }

  Future<bool> _showPhonePromptDialog() async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isSaving = false;

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Mobile Number Required',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'The engineer needs your contact number to arrange the site visit.',
                      style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: controller,
                      keyboardType: TextInputType.phone,
                      maxLength: 10,
                      decoration: const InputDecoration(
                        prefixText: '+91 ',
                        hintText: '10-digit mobile number',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                      validator: (val) {
                        if (!RegExp(r'^[6-9]\d{9}$').hasMatch(val?.trim() ?? '')) {
                          return 'Enter a valid 10-digit mobile number';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: isSaving ? null : () async {
                        if (!formKey.currentState!.validate()) return;
                        setModalState(() => isSaving = true);
                        final enteredPhone = controller.text.trim();
                        try {
                          final token = UserSession().token;
                          if (token != null && token.isNotEmpty) {
                            await ApiClient().dio.patch(
                              '/auth/phone',
                              data: {'phoneNumber': enteredPhone},
                              options: Options(headers: {'Authorization': 'Bearer $token'}),
                            );
                          }
                        } catch (e) {
                          debugPrint('Could not update phone on remote: $e');
                        }
                        await UserSession().setUser(phone: enteredPhone);
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      },
                      child: isSaving
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Save & Continue'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    return result ?? false;
  }

  void _showLoginRequiredDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Sign in to continue'),
        content: const Text(
          'Please sign in to pay the engineer visit fee and confirm your booking.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
              );
            },
            child: const Text('Sign In'),
          ),
        ],
      ),
    );
  }

  void _showPaymentError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFFEF4444),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  String _cleanError(Object error) =>
      error.toString().replaceFirst('Exception: ', '');

  Future<void> _startInspectionPayment() async {
    if (_isSubmitting) return;

    if (!UserSession().isLoggedIn) {
      _showLoginRequiredDialog();
      return;
    }

    if ((_selectedCategory ?? '').trim().isEmpty ||
        (_selectedSubService ?? '').trim().isEmpty) {
      _showPaymentError('Please select a service and sub-service before payment.');
      return;
    }

    final city = _canonicalCity(_cityController.text);
    if (city == null) {
      _showPaymentError(
        _supportedCities.isEmpty
            ? 'Please enter the city where the visit is required.'
            : 'Please enter a serviceable city (${_supportedCities.join(', ')}).',
      );
      return;
    }

    // The backend rejects a request whose city has no master row and a
    // sub-service that is not offered in that city. Both checks happen after
    // the money is gone, so they must be made before the checkout opens.
    final availabilityError = await _checkServiceAvailableInCity(city);
    if (availabilityError != null) {
      _showPaymentError(availabilityError);
      return;
    }

    if (UserSession().phone == null || UserSession().phone!.trim().isEmpty) {
      final phoneEntered = await _showPhonePromptDialog();
      if (!phoneEntered) return;
    }
    if (!mounted) return;

    // Store the canonical city so the request matches the City master row.
    _cityController.text = city;

    setState(() => _isSubmitting = true);

    final session = UserSession();
    final email = (session.email != null && session.email!.contains('@'))
        ? session.email!
        : '';
    final phone = session.phone?.trim() ?? '';
    final fee = _selectedInspectionFee;

    _paymentService.createOrderAndOpenCheckout(
      context: context,
      amount: fee,
      city: city,
      paymentType: 'INSPECTION',
      subServiceId: _selectedSubServiceId,
      merchantName: 'Hipro',
      description: '${_selectedSubService ?? 'Service Visit'} - Engineer Visit Fee',
      prefillName: session.name ?? '',
      prefillPhone: phone,
      prefillEmail: email,
      onOrderCreated: (order) {
        // The server owns the price. Surface its figure so the amount shown
        // to the customer is the amount the gateway will debit.
        if (!mounted) return;
        setState(() => _serverInspectionFee = order.amount);
      },
      onSuccess: _handleInspectionPaymentSuccess,
      onError: (failure) {
        if (mounted) setState(() => _isSubmitting = false);
        _handleInspectionPaymentError(failure);
      },
      onWallet: _handleExternalWallet,
    );
  }

  /// Returns an error message when the selected sub-service is not offered in
  /// the chosen city. Returns null when it is fine (or the check could not be
  /// performed because of a network error).
  Future<String?> _checkServiceAvailableInCity(String city) async {
    final subId = _selectedSubServiceId;
    if (subId == null || subId.isEmpty) return null;
    try {
      final response = await ApiClient().dio.get(
        '/services',
        queryParameters: {'city': city},
      );
      final dynamic list =
          response.data['services'] ?? response.data['data'] ?? response.data;
      if (list is! List) return null;
      for (final item in list) {
        final subs = item is Map ? item['subServices'] : null;
        if (subs is! List) continue;
        for (final s in subs) {
          if (s is Map && (s['id'] ?? '').toString() == subId) return null;
        }
      }
      return '$_selectedSubService is not available in $city. '
          'Please choose a service offered in your city.';
    } catch (e) {
      debugPrint('City availability check failed: $e');
      return null;
    }
  }

  void _handleInspectionPaymentSuccess(PaymentSuccessResponse response) async {
    final paymentId = response.paymentId?.trim() ?? '';
    if (paymentId.isEmpty) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _showPaymentError('Payment succeeded but no payment ID was returned.');
      return;
    }

    // The money is gone. From here on the flow may only retry writing the
    // request record with this payment id, it must never open a second
    // checkout and debit the customer twice.
    final pending = PendingPayment(
      kind: PendingPayment.kindInspection,
      paymentId: paymentId,
      orderId: response.orderId,
      signature: response.signature,
      amount: _serverInspectionFee ?? _selectedInspectionFee,
      payload: _buildInspectionSubmission(
        paymentId: paymentId,
        orderId: response.orderId,
        signature: response.signature,
      ),
      createdAt: DateTime.now(),
    );

    if (mounted) {
      setState(() {
        _paymentCaptured = true;
        _pendingPayment = pending;
      });
    }

    // The payment reference is stored before the verification, so an
    // interrupted verification can never lose the only link to the money
    // that left the customer's account.
    await PendingPaymentStore.save(pending);

    final verifyResult = await _paymentService.verifyPayment(
      paymentId: paymentId,
      orderId: response.orderId,
      signature: response.signature,
      subServiceId: _selectedSubServiceId,
    );

    if (!verifyResult.verified) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _showPaymentError(
        '${verifyResult.message} (Payment ID: $paymentId). Please contact support if amount was debited.',
      );
      return;
    }

    await _submitInspectionRequest(pending);
  }

  Map<String, dynamic> _buildInspectionSubmission({
    required String paymentId,
    String? orderId,
    String? signature,
  }) {
    final allMedia = [..._uploadPhotoUrls, ..._uploadVideoUrls];
    final sizeText = _areaController.text.trim().isNotEmpty
        ? '${_areaController.text.trim()} sq ft'
        : '';
    final addressText = _addressController.text.trim();
    final cityText = _cityController.text.trim();
    final fullAddress = [addressText, cityText].where((s) => s.isNotEmpty).join(', ');

    return {
      'categoryId':
          _selectedCategory != null ? 'cat_${_selectedCategory!.toLowerCase()}' : '',
      'categoryName': _selectedCategory ?? '',
      'subServiceName': _selectedSubService ?? '',
      'serviceId': widget.preselectedService?.id,
      'subServiceId': _selectedSubServiceId ?? widget.preselectedSubService?.id,
      'issueDescription': _descriptionController.text.trim(),
      'photos': allMedia,
      'propertyType': _propertyType,
      'propertySize': sizeText,
      'address': fullAddress,
      'location': cityText.isNotEmpty ? cityText : fullAddress,
      'city': cityText.isNotEmpty ? cityText : UserSession().selectedCity,
      'preferredDate': _preferredDate.toIso8601String().split('T')[0],
      'preferredTime': _preferredTime,
      'customerName': UserSession().name,
      'customerPhone': UserSession().phone,
      'inspectionFee': _serverInspectionFee ?? _selectedInspectionFee,
      'razorpayPaymentId': paymentId,
      'razorpayOrderId': orderId,
      'razorpaySignature': signature,
    };
  }

  void _handleInspectionPaymentError(PaymentFailureResponse response) {
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    String err = response.message ?? 'Payment failed or cancelled.';
    if (response.code == Razorpay.PAYMENT_CANCELLED) {
      err = 'Payment cancelled. Your inspection booking was not submitted.';
    } else if (response.code == Razorpay.NETWORK_ERROR) {
      err = 'Network connection error during payment. Please check internet and retry.';
    }
    _showPaymentError(err);
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Wallet chosen: ${response.walletName}')),
    );
  }

  /// Retries the request write for a payment that was already captured. The
  /// payment is confirmed with the gateway first, because the request
  /// endpoint does not check it.
  Future<void> _retryInspectionSubmission(PendingPayment pending) async {
    setState(() => _isSubmitting = true);

    final verifyResult = await _paymentService.verifyPayment(
      paymentId: pending.paymentId,
      orderId: pending.orderId,
      signature: pending.signature,
      subServiceId: _selectedSubServiceId,
    );

    if (!verifyResult.verified) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _showPaymentError(
        '${verifyResult.message} (Payment ID: ${pending.paymentId}). '
        'Please contact support if the amount was debited.',
      );
      return;
    }

    await _submitInspectionRequest(pending);
  }

  Future<void> _submitInspectionRequest(PendingPayment pending) async {
    if (!_isSubmitting) {
      setState(() => _isSubmitting = true);
    }

    try {
      final submission = pending.payload;
      final newReq = await appState.submitRequest(
        categoryId: (submission['categoryId'] ?? '').toString(),
        categoryName: (submission['categoryName'] ?? '').toString(),
        subServiceName: (submission['subServiceName'] ?? '').toString(),
        issueDescription: (submission['issueDescription'] ?? '').toString(),
        photos: ((submission['photos'] as List<dynamic>?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        propertyType: (submission['propertyType'] ?? '').toString(),
        propertySize: submission['propertySize']?.toString(),
        address: (submission['address'] ?? '').toString(),
        location: submission['location']?.toString(),
        serviceId: submission['serviceId']?.toString(),
        subServiceId: submission['subServiceId']?.toString(),
        preferredDate: submission['preferredDate']?.toString(),
        preferredTime: submission['preferredTime']?.toString(),
        customerName: submission['customerName']?.toString(),
        customerPhone: submission['customerPhone']?.toString(),
        city: submission['city']?.toString(),
        inspectionFee: (submission['inspectionFee'] as num?)?.toDouble(),
        razorpayPaymentId: pending.paymentId,
        razorpayOrderId: pending.orderId,
        razorpaySignature: pending.signature,
      );
      if (newReq.requestNumber.trim().isEmpty) {
        throw Exception('Failed to create request, No request number generated');
      }

      await PendingPaymentStore.clear();

      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _paymentCaptured = false;
        _pendingPayment = null;
      });
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => InspectionSuccessScreen(
            requestId: newReq.requestNumber,
            amountPaid: pending.amount,
            paymentId: pending.paymentId,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      debugPrint('Inspection request creation failed: $e');
      final msg = _cleanError(e);
      _showInspectionCreationFailure(pending, msg);
    }
  }

  /// The payment succeeded but the inspection record could not be written.
  /// The customer must be able to retry with the payment id that was already
  /// captured, never with a new charge.
  void _showInspectionCreationFailure(PendingPayment pending, String errMsg) {
    setState(() => _isSubmitting = false);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444), size: 28),
            SizedBox(width: 8),
            Expanded(
              child: Text('Inspection Notice',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Your payment was processed, but the site visit request could not be recorded by the server.',
              style: TextStyle(fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Payment ID: ${pending.paymentId}',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                  if (pending.orderId != null && pending.orderId!.isNotEmpty)
                    Text('Order ID: ${pending.orderId}',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF4B5563))),
                  const SizedBox(height: 4),
                  Text('Error: $errMsg',
                      style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626))),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Retry now to submit your site visit request using the payment you already made. If it still fails, please contact Hipro support with this Payment ID.',
              style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _retryInspectionSubmission(pending);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1864E8),
              foregroundColor: Colors.white,
            ),
            child: const Text('Retry Now'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!UserSession().isLoggedIn) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: const Text(
            'Book Inspection',
            style: TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          iconTheme: const IconThemeData(color: Color(0xFF0F172A)),
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InspectionIntro(
                  onBook: _signInForInspection,
                  onPhoto: _signInForInspection,
                ),
                const SizedBox(height: 24),
                const Text(
                  'Sign in to book an inspection',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Please sign in first so we can save your details, upload site photos, and assign a site engineer.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: Color(0xFF64748B),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _signInForInspection,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Sign In / Register',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () {
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    }
                  },
                  child: const Text(
                    'Go Back',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return PopScope(
      canPop: _currentStep == 1 && Navigator.of(context).canPop(),
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_currentStep > 1) {
          setState(() => _currentStep--);
        } else if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const MainNavScreen()),
            (route) => false,
          );
        }
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            color: const Color(0xFF0F172A),
            onPressed: () {
              if (_currentStep > 1) {
                setState(() => _currentStep--);
              } else if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (context) => const MainNavScreen()),
                  (route) => false,
                );
              }
            },
          ),
        title: const Text(
          'Inspection & Quote',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        centerTitle: false,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Top Step Progress Indicator
            _buildStepper(),

            const Divider(color: Color(0xFFF1F5F9), height: 1),

            // Form Content per Step
            Expanded(
              child: SingleChildScrollView(
                key: ValueKey(_currentStep),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 20,
                ),
                child: _buildCurrentStepView(),
              ),
            ),

            // Bottom Action Bar
            Container(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(color: Color(0xFFF1F5F9)),
                ),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: (_isLoadingData || _isSubmitting || _isUploadingImage)
                      ? null
                      : (_paymentCaptured && _pendingPayment != null)
                          // The payment is already captured: only the record
                          // write may be retried.
                          ? () => _retryInspectionSubmission(_pendingPayment!)
                          : _onNext,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7C3AED),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _paymentCaptured
                              ? 'Retry Request Submission'
                              : _currentStep == 4
                                  ? 'Schedule Engineer Visit (₹${(_serverInspectionFee ?? _selectedInspectionFee).toInt()}) →'
                                  : 'Next →',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

  Widget _buildStepper() {
    final steps = ['Issue', 'Details', 'Photos', 'Confirm'];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          for (int i = 0; i < steps.length; i++) ...[
            Expanded(
              flex: 3,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: (i + 1) <= _currentStep
                          ? const Color(0xFF1864E8)
                          : const Color(0xFFF1F5F9),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: (i + 1) < _currentStep
                          ? const Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: Colors.white,
                            )
                          : Text(
                              '${i + 1}',
                              style: TextStyle(
                                color: (i + 1) == _currentStep
                                    ? Colors.white
                                    : const Color(0xFF64748B),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    steps[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: (i + 1) == _currentStep
                          ? const Color(0xFF0F172A)
                          : const Color(0xFF94A3B8),
                      fontSize: 11,
                      fontWeight: (i + 1) == _currentStep
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            if (i < steps.length - 1)
              Expanded(
                flex: 2,
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.only(bottom: 18),
                  color: (i + 1) < _currentStep
                      ? const Color(0xFF1864E8)
                      : const Color(0xFFE2E8F0),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildCurrentStepView() {
    switch (_currentStep) {
      case 1:
        return _buildStep1Service();
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStep2Details(),
            const SizedBox(height: 24),
            _buildStep4Location(),
          ],
        );
      case 3:
        return _buildStep3Photos();
      case 4:
        return _buildStep5Payment();
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildInitialsAvatar(String text, double size) {
    final letter = text.trim().isNotEmpty ? text.trim()[0].toUpperCase() : 'S';
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Color(0xFFEFF6FF),
      ),
      child: Text(
        letter,
        style: TextStyle(
          color: const Color(0xFF1864E8),
          fontSize: size * 0.44,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _buildProfessionalDropdown({
    required String label,
    required String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    IconData? prefixIcon,
    Map<String, String>? itemIcons,
    String? fallbackImageUrl,
  }) {
    final effectiveValue = items.contains(value)
        ? value
        : (items.isNotEmpty ? items.first : null);
    final bool isServiceSelector = itemIcons != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF334155),
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 62,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: effectiveValue,
              dropdownColor: Colors.white,
              borderRadius: BorderRadius.circular(16),
              elevation: 8,
              menuMaxHeight: 350,
              icon: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Color(0xFF475569),
                  size: 22,
                ),
              ),
              selectedItemBuilder: (BuildContext context) {
                return items.map((String item) {
                  final rawUrl = itemIcons?[item] ?? itemIcons?[item.trim()] ?? fallbackImageUrl;
                  final hasImage = isServiceSelector && rawUrl != null && rawUrl.isNotEmpty && rawUrl.startsWith('http');

                  return Row(
                    children: [
                      if (isServiceSelector)
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: hasImage
                                ? CachedNetworkImage(
                                    imageUrl: rawUrl,
                                    width: 36,
                                    height: 36,
                                    fit: BoxFit.cover,
                                    filterQuality: FilterQuality.high,
                                    fadeInDuration: const Duration(milliseconds: 100),
                                    fadeOutDuration: const Duration(milliseconds: 100),
                                    placeholder: (_, _) => Shimmer.fromColors(
                                      baseColor: const Color(0xFFE2E8F0),
                                      highlightColor: const Color(0xFFF8FAFC),
                                      child: Container(
                                        width: 36,
                                        height: 36,
                                        color: Colors.white,
                                      ),
                                    ),
                                    errorWidget: (_, _, _) => _buildInitialsAvatar(item, 36),
                                  )
                                : _buildInitialsAvatar(item, 36),
                          ),
                        )
                      else
                        Icon(
                          prefixIcon ?? Icons.category_rounded,
                          color: const Color(0xFF1864E8),
                          size: 22,
                        ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          item,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList();
              },
              items: items.map((item) {
                final isSelected = item == effectiveValue;
                final rawUrl = itemIcons?[item] ?? itemIcons?[item.trim()] ?? fallbackImageUrl;
                final hasImage = isServiceSelector && rawUrl != null && rawUrl.isNotEmpty && rawUrl.startsWith('http');

                return DropdownMenuItem<String>(
                  value: item,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        if (isServiceSelector)
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: isSelected
                                    ? const Color(0xFF1864E8).withValues(alpha: 0.3)
                                    : const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(7),
                              child: hasImage
                                  ? CachedNetworkImage(
                                      imageUrl: rawUrl,
                                      width: 32,
                                      height: 32,
                                      fit: BoxFit.cover,
                                      filterQuality: FilterQuality.high,
                                      fadeInDuration: const Duration(milliseconds: 100),
                                      fadeOutDuration: const Duration(milliseconds: 100),
                                      placeholder: (_, _) => Shimmer.fromColors(
                                        baseColor: const Color(0xFFE2E8F0),
                                        highlightColor: const Color(0xFFF8FAFC),
                                        child: Container(
                                          width: 32,
                                          height: 32,
                                          color: Colors.white,
                                        ),
                                      ),
                                      errorWidget: (_, _, _) => _buildInitialsAvatar(item, 32),
                                    )
                                  : _buildInitialsAvatar(item, 32),
                            ),
                          )
                        else
                          Icon(
                            prefixIcon ?? Icons.category_rounded,
                            color: isSelected
                                ? const Color(0xFF1864E8)
                                : const Color(0xFF94A3B8),
                            size: 18,
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isSelected
                                  ? const Color(0xFF1864E8)
                                  : const Color(0xFF1E293B),
                              fontSize: 13.5,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        if (isSelected)
                          const Icon(
                            Icons.check_circle_rounded,
                            color: Color(0xFF1864E8),
                            size: 18,
                          ),
                      ],
                    ),
                  ),
                );
              }).toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStep1Service() {
    if (_isLoadingData) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 60),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_categories.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 60),
          child: Text(
            'No services available. Check your connection.',
            style: TextStyle(color: Color(0xFF64748B), fontSize: 14),
          ),
        ),
      );
    }

    final rawsub = (_selectedCategory != null ? _subServices[_selectedCategory] : null) ?? [];
    final List<String> subList  = rawsub.isNotEmpty ? rawsub :['General Inspection'] ;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InspectionIntro(
          onBook: _startInspection,
          photoCount: _uploadPhotoUrls.length,
          uploadStatus: _isUploadingImage ? _uploadStatusText : null,
          onPhoto: _isUploadingImage || _uploadPhotoUrls.length >= _maxPhotos
              ? null
              : () => _showMediaSourceSheet(isVideo: false),
        ),
        const SizedBox(height: 20),
        Text(
          "What's the Issue?",
          key: _issueKey,
          style: const TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: ['Roof Leakage', 'Wall Cracks', 'Waterproofing', 'Other']
              .map((issue) {
            final selected = _descriptionController.text.contains(issue);
            return InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                setState(() {
                  if (_descriptionController.text.trim().isEmpty) {
                    _descriptionController.text = issue;
                  } else if (!selected) {
                    _descriptionController.text =
                        '${_descriptionController.text.trim()}, $issue';
                  }
                });
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFFEFF6FF)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: selected
                        ? const Color(0xFF0866F5)
                        : const Color(0xFFDBE5F7),
                  ),
                ),
                child: Text(
                  issue,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? const Color(0xFF0866F5)
                        : const Color(0xFF0F172A),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        // Visit Fee Summary Card
        Container(
          margin: const EdgeInsets.only(bottom: 18),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Engineer Visit Fee',
                    style: TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Pay work cost only after you approve the quote',
                    style: TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              )),
              Text(
                '₹${(_serverInspectionFee ?? _selectedInspectionFee).toInt()}',
                style: const TextStyle(
                  color: Color(0xFF0866F5),
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),

        _buildProfessionalDropdown(
          label: 'Select Service Category',
          value: _selectedCategory,
          items: _categories,
          itemIcons: _categoryIcons,
          prefixIcon: Icons.category_rounded,
          onChanged: (val) {
            if (val != null) {
              setState(() {
                _selectedCategory = val;
                final availablesubs = _subServices[val];
                _selectedSubService = (availablesubs != null && availablesubs.isNotEmpty)
                    ? availablesubs.first
                    : 'General Inspection';
              });
            }
          },
        ),

        const SizedBox(height: 20),

        _buildProfessionalDropdown(
          label: 'Select Sub Service',
          value: subList.contains(_selectedSubService)
              ? _selectedSubService
              : subList.first,
          items: subList,
          itemIcons: _subServiceIcons,
          fallbackImageUrl: _selectedCategory != null ? _categoryIcons[_selectedCategory] : null,
          prefixIcon: Icons.handyman_rounded,
          onChanged: (val) {
            if (val != null) {
              setState(() => _selectedSubService = val);
            }
          },
        ),

        const SizedBox(height: 20),

        const Text(
          'Description',
          style: TextStyle(
            color: Color(0xFF334155),
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
          ),
          child: TextField(
            controller: _descriptionController,
            maxLines: 8,
            minLines: 6,
            maxLength: 500,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 15.5,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
            decoration: const InputDecoration(
              hintText: 'Describe the issue or work required in detail...',
              hintStyle: TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 14.5,
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              errorBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              contentPadding: EdgeInsets.all(18),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStep2Details() {
    final types = ['Residential Villa', 'Commercial Building', 'Apartment', 'Industrial Plot'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildProfessionalDropdown(
          label: 'Property Type',
          value: _propertyType,
          items: types,
          prefixIcon: Icons.apartment_rounded,
          onChanged: (val) {
            if (val != null) setState(() => _propertyType = val);
          },
        ),
        const SizedBox(height: 20),

        const Text(
          'Estimated Area (sq.ft)',
          style: TextStyle(
            color: Color(0xFF334155),
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: TextField(
            controller: _areaController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              hintText: 'e.g. 1500',
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStep3Photos() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Upload Photos & Video / Site Evidence',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Add clear photos or short video clips of the damage, seepage, or work site.',
          style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
        ),
        const SizedBox(height: 20),

        // Tappable Upload Cards (Photos and Video with Video Icon)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _buildUploadCard(
                  icon: Icons.add_photo_alternate_outlined,
                  title: 'Upload Photos (${_uploadPhotoUrls.length}/$_maxPhotos)',
                  subtitle: _uploadPhotoUrls.length >= _maxPhotos
                      ? 'Max $_maxPhotos photos added'
                      : 'Select up to ${_maxPhotos - _uploadPhotoUrls.length} more',
                  isLoading: _isUploadingImage,
                  loadingText: _uploadStatusText,
                  onTap: _uploadPhotoUrls.length >= _maxPhotos
                      ? () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Maximum 6 photos already added. Delete some to add new ones.'),
                            ),
                          );
                        }
                      : () => _showMediaSourceSheet(isVideo: false),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _buildUploadCard(
                  icon: Icons.videocam_outlined,
                  title: 'Upload Video',
                  subtitle: 'MP4 up to 60s',
                  isLoading: _isUploadingVideo,
                  loadingText: 'Uploading...',
                  onTap: () => _showMediaSourceSheet(isVideo: true),
                ),
              ),
            ],
          ),
        ),

        // Uploaded Images Preview Grid
        if (_uploadPhotoUrls.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Uploaded Photos (${_uploadPhotoUrls.length}/$_maxPhotos):',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _uploadPhotoUrls.map((url) {
              final apiOrigin = AppConstants.baseUrl.replaceFirst(RegExp(r'/api/v\d+/?$'), '');
              String resolvedUrl = url.trim();
              if (resolvedUrl.startsWith('/')) {
                resolvedUrl = '$apiOrigin$resolvedUrl';
              } else if (resolvedUrl.startsWith('http://localhost:') ||
                  resolvedUrl.startsWith('http://127.0.0.1:') ||
                  resolvedUrl.contains('hipro-app-8.onrender.com')) {
                final uri = Uri.tryParse(resolvedUrl);
                if (uri != null) {
                  resolvedUrl = '$apiOrigin${uri.path}${uri.hasQuery ? '?${uri.query}' : ''}';
                }
              }
              return SizedBox(
                width: 84,
                height: 84,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(11),
                        child: CachedNetworkImage(
                          imageUrl: resolvedUrl,
                          width: 84,
                          height: 84,
                          fit: BoxFit.cover,
                          placeholder: (_, _) => const Center(
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                          errorWidget: (_, _, _) => const Center(
                            child: Icon(
                              Icons.broken_image_outlined,
                              size: 24,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _uploadPhotoUrls.remove(url));
                        },
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            size: 13,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],

        // Uploaded Videos Preview Grid
        if (_uploadVideoUrls.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Uploaded Videos (${_uploadVideoUrls.length}):',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _uploadVideoUrls.asMap().entries.map((entry) {
              final index = entry.key + 1;
              final url = entry.value;
              return Stack(
                children: [
                  Container(
                    width: 90,
                    height: 80,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF334155)),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.play_circle_fill_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Video $index',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 2,
                    right: 2,
                    child: GestureDetector(
                      onTap: () {
                        setState(() => _uploadVideoUrls.remove(url));
                      },
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildUploadCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isLoading,
    required String loadingText,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: (_isUploadingImage || _isUploadingVideo) ? null : onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 136),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF1864E8).withValues(alpha: 0.35),
            width: 1.5,
          ),
        ),
        child: Center(
          child: isLoading
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      loadingText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF1864E8),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1864E8).withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        icon,
                        color: const Color(0xFF1864E8),
                        size: 28,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 10.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildPaymentSummaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 13,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep5Payment() {
    final fee = _selectedInspectionFee;
    final address = [
      _addressController.text.trim(),
      _cityController.text.trim(),
    ].where((s) => s.isNotEmpty).join(', ');
    final propertySize = _areaController.text.trim();
    final isLoggedIn = UserSession().isLoggedIn;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Engineer visit & quotation promise
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFBFDBFE)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: const Color(0xFF1864E8),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.engineering_rounded,
                  size: 20,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'What happens after payment?',
                      style: TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Our engineer will come to your site, analyze your working requirement, and give the quotation.',
                      style: TextStyle(
                        color: Color(0xFF334155),
                        fontSize: 12.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),
        const Text(
          'Booking Summary',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            children: [
              _buildPaymentSummaryRow('Service', _selectedCategory ?? '-'),
              _buildPaymentSummaryRow('Sub-service', _selectedSubService ?? '-'),
              _buildPaymentSummaryRow('Property Type', _propertyType),
              if (propertySize.isNotEmpty)
                _buildPaymentSummaryRow('Area', '$propertySize sq ft'),
              _buildPaymentSummaryRow(
                'Site Address',
                address.isNotEmpty ? address : '-',
              ),
              _buildPaymentSummaryRow(
                'Visit Date',
                '${_preferredDate.day.toString().padLeft(2, '0')} ${_monthLabel(_preferredDate.month)} ${_preferredDate.year}',
              ),
              _buildPaymentSummaryRow('Preferred Slot', _preferredTime),
            ],
          ),
        ),

        const SizedBox(height: 24),
        const Text(
          'Payment Details',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.home_repair_service_rounded,
                      size: 18,
                      color: Color(0xFF1864E8),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Engineer Visit Fee',
                      style: TextStyle(
                        color: Color(0xFF334155),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '₹${fee.toInt()}',
                    style: const TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1, color: Color(0xFFE2E8F0)),
              ),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Total Payable',
                      style: TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '₹${fee.toInt()}',
                    style: const TextStyle(
                      color: Color(0xFF1864E8),
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'This is the one-time fee for the engineer visit. The work price is sent to you as a quote after the visit, and you pay it only after you approve it.',
                  style: TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F3FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFDDD6FE)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.verified_user_outlined,
                size: 18,
                color: Color(0xFF7C3AED),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  '100% secure payment via Razorpay. UPI, Debit/Credit Card and Net Banking accepted.',
                  style: TextStyle(
                    color: Color(0xFF4C1D95),
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),

        if (!isLoggedIn) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: Color(0xFFD97706),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Please sign in to pay the engineer visit fee and confirm your booking.',
                    style: TextStyle(
                      color: Color(0xFF92400E),
                      fontSize: 11.5,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStep4Location() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Site Address',
          style: TextStyle(
            color: Color(0xFF334155),
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: TextField(
            controller: _addressController,
            decoration: const InputDecoration(
              hintText: 'Plot/Street address',
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'City / State',
          style: TextStyle(
            color: Color(0xFF334155),
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: TextField(
            controller: _cityController,
            decoration: const InputDecoration(
              hintText: 'City, State, Pincode',
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Visit Date',
          style: TextStyle(
            color: Color(0xFF334155),
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        _buildVisitDatePicker(),
        const SizedBox(height: 20),
        _buildProfessionalDropdown(
          label: 'Preferred Slot',
          value: _preferredTime,
          items: const [
            'Morning (09:00 AM - 12:00 PM)',
            'Afternoon (01:00 PM - 04:00 PM)',
            'Evening (04:00 PM - 07:00 PM)',
          ],
          prefixIcon: Icons.access_time_rounded,
          onChanged: (val) {
            if (val != null) setState(() => _preferredTime = val);
          },
        ),
      ],
    );
  }

  /// The customer picks the day the engineer should visit. It cannot be in the
  /// past, because the engineer has to be scheduled.
  Widget _buildVisitDatePicker() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = _preferredDate;
    final label =
        '${picked.day.toString().padLeft(2, '0')} ${_monthLabel(picked.month)} ${picked.year}';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final pickedDate = await showDatePicker(
            context: context,
            initialDate: _preferredDate.isBefore(today) ? today : _preferredDate,
            firstDate: today,
            lastDate: today.add(const Duration(days: 90)),
            builder: (context, child) => Theme(
              data: Theme.of(context).copyWith(
                colorScheme: const ColorScheme.light(primary: Color(0xFF2563EB)),
              ),
              child: child!,
            ),
          );
          if (pickedDate != null && mounted) {
            setState(() => _preferredDate = pickedDate);
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              const Icon(Icons.event_rounded, size: 18, color: Color(0xFF64748B)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(Icons.calendar_today_rounded,
                  size: 16, color: Color(0xFF64748B)),
            ],
          ),
        ),
      ),
    );
  }

  String _monthLabel(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month - 1];
  }
}
