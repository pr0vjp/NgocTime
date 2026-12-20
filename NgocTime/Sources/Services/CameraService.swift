import Foundation
import AVFoundation
import UIKit

/// Điều khiển AVCaptureSession chụp ảnh, quay video, lấy nét, zoom và đèn flash.
final class CameraService: NSObject, ObservableObject {
    @Published var isSessionRunning = false
    @Published var isRecording = false
    @Published var recordingDuration: TimeInterval = 0
    @Published var currentPosition: AVCaptureDevice.Position = .back
    @Published var zoomFactor: CGFloat = 1.0
    @Published var hasUltraWide: Bool = false
    @Published var cameraPermissionDenied: Bool = false
    @Published var isSimulatorOrUnavailable: Bool = false

    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.ngoctime.camera.session")
    private let photoOutput = AVCapturePhotoOutput()
    private let movieOutput = AVCaptureMovieFileOutput()

    private var videoInput: AVCaptureDeviceInput?
    private var audioInput: AVCaptureDeviceInput?
    private var currentDevice: AVCaptureDevice?
    private var isConfigured = false

    private var photoCompletion: ((Result<UIImage, Error>) -> Void)?
    private var videoCompletion: ((Result<URL, Error>) -> Void)?
    private var recordingTimer: Timer?
    private var recordingStartRealDate: Date?

    func checkPermissionsAndConfigure() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureAndStart()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    if granted {
                        self?.configureAndStart()
                    } else {
                        self?.cameraPermissionDenied = true
                    }
                }
            }
        case .denied, .restricted:
            DispatchQueue.main.async {
                self.cameraPermissionDenied = true
            }
        @unknown default:
            break
        }
    }

    private func configureAndStart() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if !self.isConfigured {
                self.configureSession(position: self.currentPosition)
            }
            if !self.session.isRunning && !self.isSimulatorOrUnavailable {
                self.session.startRunning()
                DispatchQueue.main.async {
                    self.isSessionRunning = self.session.isRunning
                }
            }
        }
    }

    func stopSession() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
                DispatchQueue.main.async {
                    self.isSessionRunning = false
                }
            }
        }
    }

    private func configureSession(position: AVCaptureDevice.Position) {
        session.beginConfiguration()
        session.sessionPreset = .high

        // Xóa input cũ nếu có
        if let existingVideo = videoInput {
            session.removeInput(existingVideo)
            videoInput = nil
        }
        if let existingAudio = audioInput {
            session.removeInput(existingAudio)
            audioInput = nil
        }

        guard let device = bestCameraDevice(for: position) else {
            session.commitConfiguration()
            DispatchQueue.main.async {
                self.isSimulatorOrUnavailable = true
            }
            return
        }

        do {
            let input = try AVCaptureDeviceInput(device: device)
            if session.canAddInput(input) {
                session.addInput(input)
                videoInput = input
                currentDevice = device
            }
        } catch {
            session.commitConfiguration()
            DispatchQueue.main.async {
                self.isSimulatorOrUnavailable = true
            }
            return
        }

        // Thêm micro nếu được phép (không bắt buộc để tránh crash khi chỉ cấp Camera).
        if AVCaptureDevice.authorizationStatus(for: .audio) == .authorized,
           let mic = AVCaptureDevice.default(for: .audio),
           let micInput = try? AVCaptureDeviceInput(device: mic),
           session.canAddInput(micInput) {
            session.addInput(micInput)
            audioInput = micInput
        }

        if !session.outputs.contains(photoOutput), session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
            photoOutput.isHighResolutionCaptureEnabled = true
        }
        if !session.outputs.contains(movieOutput), session.canAddOutput(movieOutput) {
            session.addOutput(movieOutput)
        }

        session.commitConfiguration()
        isConfigured = true

        let ultraWideAvailable = (position == .back) &&
            (AVCaptureDevice.default(.builtInUltraWideCamera, for: .video, position: .back) != nil)
        let defaultZoom: CGFloat = (device.deviceType == .builtInTripleCamera || device.deviceType == .builtInDualWideCamera) ? 2.0 : 1.0
        if device.deviceType == .builtInTripleCamera || device.deviceType == .builtInDualWideCamera {
            let clamped = max(device.minAvailableVideoZoomFactor, min(device.maxAvailableVideoZoomFactor, defaultZoom))
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                device.videoZoomFactor = clamped
            } catch {
                // Bỏ qua nếu thiết bị tạm bận
            }
        }

        DispatchQueue.main.async {
            self.hasUltraWide = ultraWideAvailable
            self.zoomFactor = 1.0
            self.isSimulatorOrUnavailable = false
        }
    }

    private func bestCameraDevice(for position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        if position == .back {
            if let triple = AVCaptureDevice.default(.builtInTripleCamera, for: .video, position: .back) {
                return triple
            }
            if let dualWide = AVCaptureDevice.default(.builtInDualWideCamera, for: .video, position: .back) {
                return dualWide
            }
            if let wide = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) {
                return wide
            }
        }
        return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
    }

    func switchCamera() {
        let next: AVCaptureDevice.Position = (currentPosition == .back) ? .front : .back
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            self.configureSession(position: next)
            DispatchQueue.main.async {
                self.currentPosition = next
            }
        }
    }

    /// Đặt mức zoom hiển thị (0.5x, 1x, 2x...) quy đổi về videoZoomFactor phần cứng.
    func setDisplayZoom(_ displayZoom: CGFloat) {
        sessionQueue.async { [weak self] in
            guard let self = self, let device = self.currentDevice else { return }
            let baseFactor: CGFloat = (device.deviceType == .builtInTripleCamera || device.deviceType == .builtInDualWideCamera) ? 2.0 : 1.0
            let targetHardware = max(device.minAvailableVideoZoomFactor, min(device.maxAvailableVideoZoomFactor, displayZoom * baseFactor))
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                device.videoZoomFactor = targetHardware
                DispatchQueue.main.async {
                    self.zoomFactor = targetHardware / baseFactor
                }
            } catch {
                // Bỏ qua lỗi khóa cấu hình tạm thời
            }
        }
    }

    func focus(at devicePoint: CGPoint) {
        sessionQueue.async { [weak self] in
            guard let device = self?.currentDevice else { return }
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                if device.isFocusPointOfInterestSupported {
                    device.focusPointOfInterest = devicePoint
                    if device.isFocusModeSupported(.continuousAutoFocus) {
                        device.focusMode = .continuousAutoFocus
                    }
                }
                if device.isExposurePointOfInterestSupported {
                    device.exposurePointOfInterest = devicePoint
                    if device.isExposureModeSupported(.continuousAutoExposure) {
                        device.exposureMode = .continuousAutoExposure
                    }
                }
            } catch {
                // Ignore
            }
        }
    }

    func setExposureBias(_ bias: Float) {
        sessionQueue.async { [weak self] in
            guard let device = self?.currentDevice else { return }
            let clamped = max(device.minExposureTargetBias, min(device.maxExposureTargetBias, bias))
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                device.setExposureTargetBias(clamped, completionHandler: nil)
            } catch {
                // Ignore
            }
        }
    }

    func capturePhoto(
        flash: FlashOption,
        videoOrientation: AVCaptureVideoOrientation = .portrait,
        completion: @escaping (Result<UIImage, Error>) -> Void
    ) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            guard self.session.isRunning else {
                DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "NgocTime", code: -1, userInfo: [NSLocalizedDescriptionKey: "Camera chưa sẵn sàng."])))
                }
                return
            }

            self.photoCompletion = completion
            let settings = AVCapturePhotoSettings()
            if self.photoOutput.supportedFlashModes.contains(self.avFlashMode(flash)) {
                settings.flashMode = self.avFlashMode(flash)
            }
            if let connection = self.photoOutput.connection(with: .video),
               connection.isVideoOrientationSupported {
                connection.videoOrientation = videoOrientation
            }
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    func startRecording(
        flash: FlashOption,
        videoOrientation: AVCaptureVideoOrientation = .portrait,
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        // Yêu cầu quyền micro nếu chưa hỏi để quay video có tiếng
        if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                if granted {
                    self?.sessionQueue.async {
                        self?.attachMicrophoneIfNeeded()
                        self?.beginMovieRecording(flash: flash, videoOrientation: videoOrientation, completion: completion)
                    }
                } else {
                    self?.beginMovieRecording(flash: flash, videoOrientation: videoOrientation, completion: completion)
                }
            }
        } else {
            beginMovieRecording(flash: flash, videoOrientation: videoOrientation, completion: completion)
        }
    }

    private func attachMicrophoneIfNeeded() {
        guard audioInput == nil,
              let mic = AVCaptureDevice.default(for: .audio),
              let micInput = try? AVCaptureDeviceInput(device: mic),
              session.canAddInput(micInput) else { return }
        session.beginConfiguration()
        session.addInput(micInput)
        audioInput = micInput
        session.commitConfiguration()
    }

    private func beginMovieRecording(
        flash: FlashOption,
        videoOrientation: AVCaptureVideoOrientation,
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            guard !self.movieOutput.isRecording else { return }

            if let device = self.currentDevice, device.hasTorch {
                let targetTorch: AVCaptureDevice.TorchMode = (flash == .on) ? .on : .off
                if device.isTorchModeSupported(targetTorch) {
                    do {
                        try device.lockForConfiguration()
                        defer { device.unlockForConfiguration() }
                        device.torchMode = targetTorch
                    } catch {
                        // Bỏ qua nếu không bật được đèn
                    }
                }
            }

            if let connection = self.movieOutput.connection(with: .video),
               connection.isVideoOrientationSupported {
                connection.videoOrientation = videoOrientation
            }

            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("NgocTime_raw_\(UUID().uuidString).mov")
            try? FileManager.default.removeItem(at: tempURL)

            self.videoCompletion = completion
            self.movieOutput.startRecording(to: tempURL, recordingDelegate: self)

            DispatchQueue.main.async {
                self.isRecording = true
                self.recordingDuration = 0
                self.recordingStartRealDate = Date()
                self.recordingTimer?.invalidate()
                self.recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
                    guard let self = self, let start = self.recordingStartRealDate else { return }
                    self.recordingDuration = Date().timeIntervalSince(start)
                }
            }
        }
    }

    func stopRecording() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if let device = self.currentDevice, device.hasTorch, device.torchMode != .off,
               device.isTorchModeSupported(.off) {
                do {
                    try device.lockForConfiguration()
                    defer { device.unlockForConfiguration() }
                    device.torchMode = .off
                } catch {
                    // Ignore
                }
            }
            if self.movieOutput.isRecording {
                self.movieOutput.stopRecording()
            }
        }
    }

    private func avFlashMode(_ option: FlashOption) -> AVCaptureDevice.FlashMode {
        switch option {
        case .auto: return .auto
        case .on: return .on
        case .off: return .off
        }
    }
}

extension CameraService: AVCapturePhotoCaptureDelegate {
    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        let handler = photoCompletion
        photoCompletion = nil

        if let error = error {
            DispatchQueue.main.async { handler?(.failure(error)) }
            return
        }
        guard let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            DispatchQueue.main.async {
                handler?(.failure(NSError(domain: "NgocTime", code: -2, userInfo: [NSLocalizedDescriptionKey: "Không đọc được dữ liệu ảnh."])))
            }
            return
        }
        DispatchQueue.main.async { handler?(.success(image)) }
    }
}

extension CameraService: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(
        _ output: AVCaptureFileOutput,
        didFinishRecordingTo outputFileURL: URL,
        from connections: [AVCaptureConnection],
        error: Error?
    ) {
        let handler = videoCompletion
        videoCompletion = nil

        DispatchQueue.main.async {
            self.recordingTimer?.invalidate()
            self.recordingTimer = nil
            self.isRecording = false
            if let error = error {
                handler?(.failure(error))
            } else {
                handler?(.success(outputFileURL))
            }
        }
    }
}
