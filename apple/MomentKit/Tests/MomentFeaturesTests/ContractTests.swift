import Testing
@testable import MomentFeatures

@MainActor @Suite struct ContractTests {
    @Test func standInsRememberWhatHappened() async {
        let talk = PreviewAnnouncer(), plan = PreviewPlanGate(open: [.frames])
        talk.say("저장했어요")
        #expect(await talk.ask(Question("지울까요?", action: "지우기")) && talk.said == ["저장했어요"])
        let opened = await plan.require(.duo)
        #expect(!opened && plan.isOpen(.frames) && plan.required == [.duo])
    }
}
