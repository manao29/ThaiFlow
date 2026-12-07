import Foundation
import ThaiFlowCore
var checks = 0
func check(_ condition: @autoclosure () -> Bool, _ message:String) { checks += 1; if !condition() { fputs("FAIL: \(message)\n",stderr); exit(1) } }
var s = Session()
let short = s.arm()!; s.cancel(); check(!s.begin(short),"short press must not record")
let token = s.arm()!; check(s.arm() == nil,"cannot double-arm"); check(s.begin(token),"start")
check(s.result("สวัสดี",final:false,token:token),"stream partial Thai"); check(!s.canDeliver,"never insert partial")
check(s.finish(),"release begins finalization"); check(!s.finish(),"release is idempotent")
check(s.result("สวัสดีครับ",final:true,token:token),"final after release"); check(s.canDeliver,"final can insert")
s.review(); check(!s.canDeliver,"insert exactly once"); check(!s.result("ซ้ำ",final:true,token:token),"ignore duplicate final")
s.cancel(); let newer = s.arm()!; _ = s.begin(newer)
check(!s.result("เก่า",final:true,token:token),"ignore old generation")
_ = s.result("ข้อความ",final:false,token:newer); s.fail(); check(s.text == "ข้อความ","error retains draft"); check(!s.canDeliver,"error cannot insert")
s.cancel(); let empty = s.arm()!; _ = s.begin(empty); _ = s.result(" \n ",final:true,token:empty); check(!s.canDeliver,"empty final")
let thai = "น้ำ ผู้หญิง เก้าอี้"
check(TextPolicy.terms("\(thai)\n\(thai)\n กรุงเทพฯ \n") == [thai,"กรุงเทพฯ"],"Thai graphemes preserved and deduplicated")
check(TextPolicy.terms((0..<150).map { "term\($0)" }.joined(separator:"\n")).count == 100,"term limit")
check(TextPolicy.terms(String(repeating:"x",count:101)).isEmpty,"long term excluded")
let r = NSRange(location:3,length:2)
check(TextPolicy.matchesSnapshot(original:"ไทย",current:"ไทย",originalRange:r,currentRange:r),"stable destination")
check(!TextPolicy.matchesSnapshot(original:"ไทย",current:"ใหม่",originalRange:r,currentRange:r),"typing invalidates destination")
check(!TextPolicy.matchesSnapshot(original:"ไทย",current:"ไทย",originalRange:r,currentRange:NSRange(location:1,length:0)),"moving cursor invalidates destination")
check(Set(Shortcut.allCases.map(\.keyCode)).count == Shortcut.allCases.count,"distinct shortcut keycodes")
print("PASS: \(checks) safety and Thai text checks")
