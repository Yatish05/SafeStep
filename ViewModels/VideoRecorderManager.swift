@preconcurrency import AVFoundation
import Photos
import SwiftUI

/// An actor to handle AVCaptureSession operations in the background safely.
actor CaptureSessionHandler {
    private var session: AVCaptureSession?
    private var videoOutput: AVCaptureMovieFileOutput?
    private var photoOutput: AVCapturePhotoOutput?
    
    func setSessionData(session: AVCaptureSession, videoOutput: AVCaptureMovieFileOutput, photoOutput: AVCapturePhotoOutput) {
        self.session = session
        self.videoOutput = videoOutput
        self.photoOutput = photoOutput
    }
    
    func startRunning() {
        session?.startRunning()
    }
    
    func stopRunning() {
        session?.stopRunning()
    }
    
    func startRecording(to url: URL, delegate: AVCaptureFileOutputRecordingDelegate) {
        guard let session = session, session.isRunning else { return }
        videoOutput?.startRecording(to: url, recordingDelegate: delegate)
    }
    
    func stopRecording() {
        videoOutput?.stopRecording()
    }
    
    func capturePhoto(delegate: AVCapturePhotoCaptureDelegate) {
        guard let session = session, session.isRunning, let pOut = photoOutput, !pOut.connections.isEmpty else { return }
        let settings = AVCapturePhotoSettings()
        pOut.capturePhoto(with: settings, delegate: delegate)
    }
    
    func clear() {
        session = nil
        videoOutput = nil
        photoOutput = nil
    }
}

@MainActor
class VideoRecorderManager: NSObject, ObservableObject, AVCaptureFileOutputRecordingDelegate, AVCapturePhotoCaptureDelegate {
    
    @Published var isRecording    = false
    @Published var photoCount     = 0
    @Published var recordingTime  = 0
    @Published var statusMessage  = ""
    @Published var previewLayer: AVCaptureVideoPreviewLayer?
    @Published var isInterrupted  = false
    
    private var isConfigured = false
    private var shouldResumeRecording = false
    
    // Dynamic Time Calculation
    private var recordingStartDate: Date?
    private var accumulatedTime: TimeInterval = 0
    private var uiUpdateTimer: Timer?
    private var photoTimer: Timer?
    
    private var videoURL: URL?

    private let handler = CaptureSessionHandler()

    func setup() {
        guard !isConfigured else { return }
        Task {
            await configureSession()
        }
    }
    
    private func configureSession() async {
        let camAuth = await AVCaptureDevice.requestAccess(for: .video)
        let micAuth = await AVCaptureDevice.requestAccess(for: .audio)
        
        guard camAuth else {
            self.statusMessage = "Camera access denied."
            return
        }
        
        let newSession = await Task.detached(priority: .userInitiated) { () -> AVCaptureSession in
            let session = AVCaptureSession()
            session.beginConfiguration()
            session.sessionPreset = .high
            
            if let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
               let input = try? AVCaptureDeviceInput(device: device),
               session.canAddInput(input) {
                session.addInput(input)
            }
            
            if micAuth,
               let mic = AVCaptureDevice.default(for: .audio),
               let input = try? AVCaptureDeviceInput(device: mic),
               session.canAddInput(input) {
                session.addInput(input)
            }
            
            let vOut = AVCaptureMovieFileOutput()
            if session.canAddOutput(vOut) { session.addOutput(vOut) }
            
            let pOut = AVCapturePhotoOutput()
            if session.canAddOutput(pOut) { session.addOutput(pOut) }
            
            session.commitConfiguration()
            
            await self.handler.setSessionData(session: session, videoOutput: vOut, photoOutput: pOut)
            await self.handler.startRunning()
            
            return session
        }.value
        
        let layer = AVCaptureVideoPreviewLayer(session: newSession)
        layer.videoGravity = .resizeAspectFill
        
        self.previewLayer = layer
        self.subscribeToLifecycleNotifications()
        self.isConfigured = true
    }
    
    private func subscribeToLifecycleNotifications() {
        NotificationCenter.default.addObserver(self, selector: #selector(appWillResignActive), name: UIApplication.willResignActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(appDidBecomeActive), name: UIApplication.didBecomeActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleRuntimeError), name: .AVCaptureSessionRuntimeError, object: nil)
    }
    
    @objc private func appWillResignActive() {
        self.isInterrupted = true
        
        if self.isRecording {
            self.shouldResumeRecording = true
            stopRecordingInternal(isPause: true)
            self.statusMessage = "Call/SMS — Video paused"
        }
        
        Task.detached(priority: .userInitiated) {
            await self.handler.stopRunning()
        }
    }
    
    @objc private func appDidBecomeActive() {
        self.isInterrupted = false
        
        Task.detached(priority: .userInitiated) {
            await self.handler.startRunning()
            
            let shouldResume = await MainActor.run { self.shouldResumeRecording }
            if shouldResume {
                await MainActor.run { self.shouldResumeRecording = false }
                // Buffer to let the camera stabilise after a call
                try? await Task.sleep(for: .milliseconds(800))
                
                await MainActor.run {
                    self.resumeRecording()
                }
            }
        }
    }
    
    @objc private func handleRuntimeError(_ notification: Notification) {
        guard let error = notification.userInfo?[AVCaptureSessionErrorKey] as? AVError else { return }
        print("VideoRecorderManager runtime error: \(error.localizedDescription)")
        
        if error.code == .mediaServicesWereReset {
            self.isConfigured = false
            Task.detached {
                await self.handler.clear()
            }
            self.setup()
        } else {
            Task.detached(priority: .userInitiated) {
                await self.handler.startRunning()
            }
        }
    }
    
    func startRecording() {
        guard !isRecording else { return }
        
        self.accumulatedTime = 0
        self.photoCount = 0
        
        startRecordingInternal()
    }
    
    private func resumeRecording() {
        guard !isRecording else { return }
        startRecordingInternal()
        self.statusMessage = "Resumed recording evidence…"
    }
    
    private func startRecordingInternal() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("SOS_Evidence_\(Date().timeIntervalSince1970).mov")
        self.videoURL = url
        
        Task.detached(priority: .userInitiated) {
            await self.handler.startRecording(to: url, delegate: self)
        }
        
        self.isRecording = true
        self.recordingStartDate = Date()
        self.statusMessage = "Recording evidence…"
        self.startTimers()
    }
    
    func stopRecording() {
        guard isRecording || shouldResumeRecording else { return }
        self.shouldResumeRecording = false
        stopRecordingInternal(isPause: false)
        
        self.statusMessage = "Evidence saved (\(self.photoCount) photos)"
        
        NotificationCenter.default.removeObserver(self)
        
        Task.detached(priority: .userInitiated) {
            await self.handler.stopRunning()
        }
        self.isConfigured = false
    }
    
    private func stopRecordingInternal(isPause: Bool) {
        self.isRecording = false
        self.stopTimers()
        
        if let start = self.recordingStartDate {
            self.accumulatedTime += Date().timeIntervalSince(start)
            self.recordingStartDate = nil
        }
        
        Task.detached(priority: .userInitiated) {
            await self.handler.stopRecording()
        }
    }
    
    private func startTimers() {
        stopTimers()
        
        uiUpdateTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            Task { @MainActor in
                self.updateRecordingTime()
            }
        }
        
        photoTimer = Timer.scheduledTimer(withTimeInterval: 8.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            Task { @MainActor in
                self.capturePhoto()
            }
        }
        
        Task {
            try? await Task.sleep(for: .seconds(1))
            self.capturePhoto()
        }
    }
    
    private func stopTimers() {
        uiUpdateTimer?.invalidate()
        uiUpdateTimer = nil
        photoTimer?.invalidate()
        photoTimer = nil
    }
    
    private func updateRecordingTime() {
        guard isRecording, let start = recordingStartDate else { return }
        let currentSegmentDuration = Date().timeIntervalSince(start)
        self.recordingTime = Int(self.accumulatedTime + currentSegmentDuration)
    }
    
    var formattedTime: String {
        let m = recordingTime / 60
        let s = recordingTime % 60
        return String(format: "%02d:%02d", m, s)
    }
    
    private func capturePhoto() {
        Task.detached(priority: .userInitiated) {
            await self.handler.capturePhoto(delegate: self)
        }
    }

    nonisolated func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo url: URL, from connections: [AVCaptureConnection], error: Error?) {
        guard error == nil else { return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized else { return }
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }
        }
    }

    nonisolated func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard error == nil, let data = photo.fileDataRepresentation(), let image = UIImage(data: data) else { return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized else { return }
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }
        }
        Task { @MainActor in self.photoCount += 1 }
    }
}

struct CameraPreviewView: UIViewRepresentable {
    @ObservedObject var camera: VideoRecorderManager

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .black
        if let layer = camera.previewLayer {
            layer.frame = view.bounds
            view.layer.addSublayer(layer)
        }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        guard let layer = camera.previewLayer else { return }
        if layer.superlayer == nil {
            layer.frame = uiView.bounds
            uiView.layer.addSublayer(layer)
        } else {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer.frame = uiView.bounds
            CATransaction.commit()
        }
    }
}
