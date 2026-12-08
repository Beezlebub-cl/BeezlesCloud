@testable import CloudNow
import Testing

@Suite("Software decode detection")
struct SoftwareDecodeDetectionTests {
    private func colorState(
        decoderPath: VideoDecoderPath?,
        videoToolboxHardwareDecode: Bool?
    ) -> StreamColorState {
        var state = StreamColorState(preference: .automatic)
        var gfn = GFNColorNegotiation()
        gfn.decoderPath = decoderPath
        gfn.videoToolboxHardwareDecode = videoToolboxHardwareDecode
        state.gfn = gfn
        return state
    }

    @Test("Hardware VideoToolbox decoding is not reported as software")
    func hardwareDecode() {
        let state = colorState(decoderPath: .hardware, videoToolboxHardwareDecode: true)

        #expect(!state.isSoftwareDecoding)
        #expect(state.gfnFallbackReason != .softwareDecoder)
    }

    @Test("Unknown VideoToolbox acceleration is not reported as software")
    func unknownDecode() {
        let state = colorState(decoderPath: .hardware, videoToolboxHardwareDecode: nil)

        #expect(!state.isSoftwareDecoding)
    }

    @Test("VideoToolbox software decoding is reported even with pixel-buffer frames")
    func videoToolboxSoftwareDecode() {
        let state = colorState(decoderPath: .hardware, videoToolboxHardwareDecode: false)

        #expect(state.isSoftwareDecoding)
        #expect(state.gfnFallbackReason == .softwareDecoder)
    }

    @Test("WebRTC software frames are reported as software")
    func webRTCSoftwareDecode() {
        let state = colorState(decoderPath: .softwareI420, videoToolboxHardwareDecode: nil)

        #expect(state.isSoftwareDecoding)
        #expect(state.gfnFallbackReason == .softwareDecoder)
    }

    @Test("Xbox sessions without GFN negotiation never report software")
    func noNegotiation() {
        let state = StreamColorState(preference: .automatic)

        #expect(!state.isSoftwareDecoding)
    }
}
