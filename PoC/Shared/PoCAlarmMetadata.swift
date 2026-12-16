import AlarmKit

/// 알람마다 함께 저장하는 정보. 앱과 Live Activity 확장이 같이 쓴다.
struct PoCAlarmMetadata: AlarmMetadata {
    /// "A" 시스템 스누즈, "B" 직접 만든 스누즈, "C" 영상 보기 버튼
    var scenario: String
    /// 시나리오 B에서 지금까지 누른 스누즈 횟수
    var snoozeCount: Int
    /// 재생할 유튜브 영상 ID
    var videoID: String
}
