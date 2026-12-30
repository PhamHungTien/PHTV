# Bộ máy gõ tiếng Việt của PHTV

Tài liệu này mô tả phần mã trong `Apps/macOS/PHTV/Engine/`: nhận từng phím của
Telex, VNI hay Simple Telex và cho biết phải đổi gì trên màn hình. Phần nhận phím
và gửi chữ ra ứng dụng nằm ngoài engine, xem [ARCHITECTURE.md](ARCHITECTURE.md).

- [Nguồn gốc](#nguồn-gốc)
- [Engine biết gì và không biết gì](#engine-biết-gì-và-không-biết-gì)
- [Đường đi của một phím](#đường-đi-của-một-phím)
- [Kết quả engine trả về](#kết-quả-engine-trả-về)
- [Một chữ trong bộ nhớ](#một-chữ-trong-bộ-nhớ)
- [Trạng thái của từ đang gõ](#trạng-thái-của-từ-đang-gõ)
- [Các tệp](#các-tệp)
- [Chính tả](#chính-tả)
- [Từ nước ngoài](#từ-nước-ngoài)
- [Từ điển](#từ-điển)
- [Gõ tắt, phụ âm nhanh, viết hoa](#gõ-tắt-phụ-âm-nhanh-viết-hoa)
- [Cài đặt, luồng và khoá](#cài-đặt-luồng-và-khoá)
- [Dùng engine ở nơi khác](#dùng-engine-ở-nơi-khác)
- [Kiểm thử](#kiểm-thử)
- [Khi sửa engine](#khi-sửa-engine)

## Nguồn gốc

Engine của PHTV được làm từ engine của **[OpenKey](https://github.com/tuyenvm/OpenKey)**
(© 2019 Mai Vũ Tuyên, GNU GPL v3), viết lại từ C++ sang Swift rồi sửa tiếp từ đó.
Các tên ngắn như `VSI`, `hBPC`, `typingWord` và các bảng nguyên âm, phụ âm là của
OpenKey. OpenKey và PHTV đều theo cách gõ mà **[UniKey](https://unikey.org/)** của
Phạm Kim Long đã làm cho quen thuộc.

| Phần | Nguồn gốc |
| --- | --- |
| Ghép dấu, đặt dấu thanh, kiểm tra chính tả lúc gõ, bảng mã, Quick Telex, phụ âm nhanh, gõ tắt | OpenKey, viết lại bằng Swift và sửa nhiều chỗ |
| Từ nước ngoài hiện đúng như đã gõ, trả lại phím khi hết từ, từ điển, quy tắc âm tiết (`PHTVVietnameseSyllable`), phụ âm tuỳ chỉnh, đối chiếu kết quả với màn hình (`alignOutput`) | PHTV |

Tệp nào làm từ OpenKey thì đầu tệp ghi rõ điều đó. GPL v3 (mục 13) cho phép kết
hợp với mã AGPL v3, là giấy phép của PHTV. Danh sách đầy đủ ở
[THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md).

## Engine biết gì và không biết gì

Engine không đọc được chữ trong ứng dụng. Nó chỉ nhớ từ đang gõ và những gì đã gõ
trước đó, tới khi con trỏ có thể đã đi nơi khác (bấm chuột, phím mũi tên, đổi ứng
dụng). Lúc ấy nơi gọi phải báo bằng `engineResetInputSession()`.

Vì vậy có một điều phải luôn đúng: **chữ engine nhớ và chữ trên màn hình là một.**
Sai một chữ thì lần sửa dấu tiếp theo sẽ xoá nhầm chữ đứng trước.

Engine chỉ dùng Foundation, không gọi AppKit, Accessibility hay lớp nào khác của
ứng dụng. Nhờ vậy cùng một engine chạy trên Mac, trong bàn phím iPhone/iPad và
trong test. Riêng `PHTVEngineSessionService` và `PHTVEngineStartupDataService` là
phần khởi động của app Mac.

## Đường đi của một phím

`PHTVVietnameseEngine.vKeyHandleEvent` nhận mã phím (theo bàn phím US, dù người
dùng đang dùng bố cục nào), Shift hay Caps Lock, và có đang giữ ⌘, ⌃, ⌥ không.

```text
phím ──► ESC và từ đang có dấu? ──► restoreToRawKeys      trả lại phím đã gõ
     │
     ├─► dấu câu, Return, mũi tên, ⌘/⌃ ──► handleWordBreak    kết thúc từ
     ├─► dấu cách ──────────────────────► handleSpace        kết thúc từ
     ├─► Backspace ─────────────────────► handleDelete       bớt chữ, hoặc mở lại từ trước
     └─► còn lại ───────────────────────► handleMainFlow
            1. nhớ phím (insertState)
            2. phím này là chữ hay là dấu?   acceptsMark, handleMainKey / insertKey
            3. dời dấu thanh nếu cần         checkGrammar      hoà + n ► hoàn
            4. viết hoa đầu câu              upperCaseFirstCharacter
            5. hiện chữ đã ghép hay phím     chooseReading     yếtr ► yester
            6. đối chiếu với màn hình        alignOutput
```

`alignOutput` là chốt chặn cuối: nó làm thử thay đổi vừa báo lên chữ đang hiện.
Kết quả không khớp với từ engine đang nhớ thì nó tự tính lại phần khác nhau. Một
nhánh báo sai số chữ cần xoá vì thế không làm hỏng văn bản.

## Kết quả engine trả về

Sau mỗi phím, `engineHookResultSnapshot()` cho biết việc cần làm:

| Trường | Ý nghĩa |
| --- | --- |
| `code` (`hCode`) | một `HookCodeState`, xem bảng dưới |
| `backspaceCount` (`hBPC`) | xoá bao nhiêu chữ trước con trỏ |
| `letters` (`hData`, `hNCC`) | gõ những chữ nào vào chỗ đó |
| `extCode` (`hExt`) | loại phím (`HookKeyKind`), để chọn cách gửi |

| `HookCodeState` | Nơi gọi phải làm |
| --- | --- |
| `doNothing` (0) | để phím đi qua như thường |
| `willProcess` (1) | xoá, gõ `letters`, bỏ phím gốc |
| `restore` (3) | xoá, gõ `letters`, rồi gõ phím gốc |
| `replaceMacro` (4) | xoá, gõ nội dung gõ tắt, rồi gõ phím gốc |
| `restoreAndStartNewSession` (5) | như `restore`, và từ này đã xong |

Ví dụ với Telex (`xoá/gõ` là số chữ xoá đi và gõ vào):

| Phím | v | i | e | e | t | j | dấu cách |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Màn hình | v | vi | vie | viê | viêt | việt | việt␣ |
| `code` xoá/gõ | 0 | 0 | 0 | 1 · 1/1 | 0 | 1 · 3/3 | 0 |

| Phím | c | a | r | s | dấu cách |
| --- | --- | --- | --- | --- | --- |
| Màn hình | c | ca | cả | cá | cars␣ |
| `code` xoá/gõ | 0 | 0 | 1 · 1/1 | 1 · 1/1 | 3 · 2/4 |

## Một chữ trong bộ nhớ

Một chữ là một số `UInt32`: mã phím và các cờ (`PHTVVietnameseData.swift`).

| Bit | Tên | Ý nghĩa |
| --- | --- | --- |
| 0–15 | `CHAR_MASK` | mã phím của chữ cái, hoặc mã ký tự khi có bit 25 |
| 16 | `CAPS_MASK` | viết hoa, hoặc nửa trên của phím dấu |
| 17 | `TONE_MASK` | mũ của â, ê, ô và gạch của đ |
| 18 | `TONEW_MASK` | móc của ơ, ư và dấu trăng của ă |
| 19–23 | `MARK1_MASK`…`MARK5_MASK` | sắc, huyền, hỏi, ngã, nặng |
| 24 | `STANDALONE_MASK` | ư hoặc ơ gõ bằng một phím (`w`, `[`, `]`) |
| 25 | `CHAR_CODE_MASK` | bit 0–15 là mã trong bảng mã đang dùng |
| 31 | `PURE_CHARACTER_MASK` | bit 0–15 là một ký tự Unicode bất kỳ (gõ tắt) |

`getCharacterCode` đổi chữ có dấu sang mã của bảng mã đang chọn (`vnCodeTable`):
Unicode, TCVN3, VNI Windows, Unicode tổ hợp, CP1258. Chữ không dấu giữ nguyên mã
phím, vì mọi bảng mã viết nó như nhau.

## Trạng thái của từ đang gõ

| Tên | Ý nghĩa |
| --- | --- |
| `typingWord`, `idx` | các chữ của từ và số chữ. Tối đa 32, phần đầu của từ dài hơn nằm ở `longWordHelper` |
| `keyStates`, `stateIdx` | các phím đã bấm để ra từ đó và số phím |
| `VSI`, `VEI`, `VWSM` | nguyên âm bắt đầu ở đâu, kết thúc ở đâu, chữ nào mang dấu thanh |
| `tempDisableKey` | từ đang sai chính tả, phím dấu thành chữ thường |
| `typingStates` | những từ, dấu cách, dấu câu trước đó. Backspace mở lại từ cuối cùng |
| `spaceCount`, `specialChar` | dấu cách và dấu câu ngay sau từ cuối cùng |
| `hMacroKey`, `hMacroRawKey` | những gì gõ từ dấu cách gần nhất, theo chữ trên màn hình và theo phím, để so với gõ tắt |
| `autoEnglishSessionActive`, `composedReading` | từ đang hiện như đã gõ, và một engine thứ hai vẫn ghép các phím đó ở phía sau |
| `capitals` | chữ kế tiếp có mở đầu câu hay không |

Bốn mức “bắt đầu lại”:

- `closeWord()`: từ đã xong, Backspace vẫn mở lại được.
- `startNewSession()`: thêm việc quên dấu cách và đầu câu.
- `resetInputSession()`: con trỏ đã ở nơi khác, quên tất cả.
- `engineForgetWord()`: quên tất cả nhưng vẫn nhớ đang ở đầu câu.

## Các tệp

| Tệp | Nội dung |
| --- | --- |
| `PHTVVietnameseEngine` | trạng thái, đường đi của phím, đối chiếu với màn hình |
| `…+Keys` | mỗi phím có nghĩa gì trong từng kiểu gõ (`PHTVTypingMethod`) |
| `…+Word` | chữ và phím của từ, các từ trước đó, đổi sang bảng mã |
| `…+Marks` | mũ, móc, đ, Quick Telex, nguyên âm kéo dài (“nhéee”) |
| `…+Tones` | dấu thanh đặt ở đâu, dời khi từ dài ra |
| `…+Spelling` | từ có phải âm tiết tiếng Việt, hoặc còn thành được không |
| `…+AsTyped` | từ nước ngoài hiện đúng như đã gõ ngay lúc gõ |
| `…+WordEnd` | hết từ thì giữ chữ đã ghép hay trả lại phím |
| `…+Shortcuts` | gõ tắt và phụ âm nhanh |
| `…+Capitals` | viết hoa đầu câu |
| `PHTVVietnameseSyllable` | âm đầu, vần và thanh nào đi được với nhau |
| `PHTVVietnameseData` | mã phím, cờ, bảng nguyên âm, phụ âm và bảng mã |
| `PHTVWordDetector` | các phím này là từ tiếng Anh hay tiếng Việt |
| `PHTVDictionaries` | tệp từ điển và từ người dùng tự thêm |
| `PHTVMacroLookup` | tìm gõ tắt |
| `PHTVEngineRuntimeFacade` | cài đặt đang dùng (`PHTVRuntimeSettings`) |
| `PHTVSharedEngine` | engine duy nhất của app và các hàm `engine…` để gọi nó |
| `PHTVEngineDataBridge` | nạp từ điển, gõ tắt và từ riêng |
| `PHTVEngineConstants` | mặt nạ bit và bảng phím ↔ ký tự cho nơi gọi |

## Chính tả

Có hai cách kiểm tra, cho hai câu hỏi khác nhau:

1. **Phím này là dấu hay là chữ?** `checkSpelling` chạy sau mỗi chữ, so từ với bảng
   phụ âm đầu, nhóm nguyên âm và phụ âm cuối. Sai thì `tempDisableKey` bật và các
   phím dấu thành chữ thường: không vần nào kết thúc bằng “g”, nên “bugs” giữ nguyên “s”.
2. **Đây có phải tiếng Việt không?** `PHTVVietnameseSyllable` biết 27 âm đầu, 163
   vần, và quy tắc giữa chúng: “k” đi với e, ê, i, y; vần kết thúc bằng c, ch, p, t
   chỉ có sắc và nặng. `isPossible` hỏi về từ đã xong, `canBegin` hỏi thêm phím nữa
   thì còn thành tiếng Việt được không: “tie” còn (“tiếng”), “yếtr” thì không.

Phụ âm người dùng tự thêm ([CUSTOM_CONSONANTS.md](CUSTOM_CONSONANTS.md)) được cả hai
bên chấp nhận.

## Từ nước ngoài

Áp dụng khi bật **Tự động khôi phục từ**.

**Đang gõ** (`chooseReading`): từ chuyển sang hiện đúng như đã gõ khi cả hai điều sau
đúng:

- không phím nào gõ thêm biến được nó thành một âm tiết tiếng Việt nữa;
- có một từ tiếng Anh thông dụng, hoặc từ người dùng tự thêm, bắt đầu bằng các phím
  đã gõ.

| Phím | y | e | s | t | e | r | d | a | y |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Màn hình | y | ye | yes | yest | yeste | yester | yesterd | yesterda | yesterday |

Từ lúc đó `composedReading` vẫn ghép cùng các phím ở phía sau. Nếu cách đọc tiếng
Việt đúng trở lại thì từ đổi lại. Backspace bỏ phím cuối cùng với những gì phím đó đã
đổi: “card” bớt “d” là “cả”.

**Hết từ** (`finishWord`): từ vẫn ghép được thành tiếng Việt thì đợi đến dấu cách hay
dấu câu.

- *Chỉ tiếng Anh*: trả lại phím khi chúng là một từ tiếng Anh và chữ đã ghép không
  phải tiếng Việt (“mảket”), không từ nào dùng (“doỏ”), hoặc có phím bị bỏ phí
  (“cars” ra “cá”). Từ trùng phím với một từ tiếng Việt thì giữ tiếng Việt: “there”
  là “thể”.
- *Không phải tiếng Việt*: trả lại phím cho mọi từ không có trong từ điển tiếng Việt.

Không bao giờ đổi chữ khi `keyStates` không còn đủ phím của cả từ (`canRestoreRawKeys`).

## Từ điển

`en_dict.bin` và `vi_dict.bin` là cây tiền tố (định dạng PHT5), đọc thẳng từ đĩa qua
bộ nhớ ánh xạ. Khi nạp, app đọc hết tệp một lần để người gõ không phải chờ đĩa.

```text
"PHT5" | số nút (UInt32) | số từ (UInt32) | các nút…
một nút: UInt32   bit 0–25  những chữ a–z đi tiếp được
                  bit 26    có một từ kết thúc ở đây
                  bit 27–28 từ đó thông dụng tới mức nào, 0–3
         rồi UInt32 cho mỗi chữ đi tiếp: vị trí nút của nó, tính từ sau 12 byte đầu
```

Số nguyên ghi theo little endian. Từ tiếng Việt được viết bằng phím Telex chuẩn: chữ
với mũ hoặc móc của nó, thanh ở cuối (“vieetj”). Mức thông dụng lấy từ SCOWL. Nguồn ở
`docs/dictionary/`, sinh lại bằng `scripts/tools/generate_dict_binary.swift`; CI báo
lỗi nếu tệp `.bin` cũ hơn nguồn.

`PHTVWordTrie` có ba câu hỏi: từ này có không và thông dụng tới đâu
(`commonness(of:)`), có từ thông dụng nào bắt đầu như vậy không (`beginsCommonWord`),
và liệt kê các từ bắt đầu như vậy (`forEachWord(beginningWith:)`).

## Gõ tắt, phụ âm nhanh, viết hoa

- **Gõ tắt** được tìm ở dấu cách hoặc dấu câu, so với cả chữ trên màn hình lẫn phím đã
  bấm. Nội dung động (ngày, giờ, clipboard) do nơi gọi điền, engine chỉ trả về mục gõ
  tắt tìm được (`engineMatchedMacro`).
- **Thay thế văn bản của macOS**: ứng dụng nào tự thay thì engine để phím đi qua
  nguyên vẹn trong lúc từ còn có thể là một cụm thay thế.
- **Phụ âm nhanh** viết đủ ra khi hết từ: “f” đầu từ là “ph”, “g” cuối từ là “ng”.
- **Viết hoa**: `Capitals` nhớ chữ kế tiếp có mở câu không. “phtv.vn” không có câu mới
  sau dấu chấm, “Xong. ” thì có.

## Cài đặt, luồng và khoá

- App ghi cài đặt vào `PHTVEngineRuntimeFacade` từ luồng chính. Mỗi phím đọc **một bản
  chụp** (`PHTVRuntimeSettings`) nên không bao giờ thấy nửa chừng một thay đổi.
- Phím đến trên luồng riêng của event tap. Mọi lời gọi qua `PHTVSharedEngine` đều giữ
  một khoá; kết quả được lấy ra trong một lần, cùng khoá đó.
- Trong lúc xử lý phím không có truy cập đĩa, mạng, Accessibility hay việc chờ nào.

## Dùng engine ở nơi khác

```swift
engineInitialize()                       // một lần, và mỗi khi đổi ô nhập
engineHandleEvent(.keyboard, .keyDown, keyCode, isShift ? 1 : isCapsLock ? 2 : 0, 0)
let change = engineHookResultSnapshot()
switch change.code {
case EngineSignalCode.doNothing:
    insert(key)
case EngineSignalCode.replaceMacro:
    // xoá change.backspaceCount chữ, chèn nội dung của engineMatchedMacro(), rồi phím
default:
    deleteBackward(change.backspaceCount)
    insert(change.letters)               // mã ký tự, hoặc mã phím khi là chữ không dấu
    if change.code != EngineSignalCode.willProcess { insert(key) }
}
```

Hai nơi đang dùng cách này: `PHTVEventCallbackService` trên Mac và `TypingSession` của
bàn phím iPhone/iPad. Trong test, tạo thẳng một `PHTVVietnameseEngine` cho nhanh.

## Kiểm thử

| Test | Kiểm tra |
| --- | --- |
| `EngineRegressionTests` | các lỗi đã sửa, thứ tự đặt dấu, bảng mã, gõ tắt |
| `ForeignWordTests` | từ tiếng Anh từng phím một; mọi âm tiết tiếng Việt theo nhiều thứ tự phím không bị coi là từ nước ngoài |
| `EngineConsistencyTests` | gõ ngẫu nhiên, engine luôn biết đúng chữ trên màn hình |
| `SentenceBeginningTests` | viết hoa đầu câu |
| `TypingPipelineTests` | cả đường đi, từ sự kiện phím tới chữ trong một ứng dụng giả |

Chạy riêng phần này: `scripts/dev.swift engine-test`. Cả đường đi:
`scripts/dev.swift typing-test`.

## Khi sửa engine

1. Viết test cho lỗi trước, rồi sửa.
2. So với bản cũ trên **toàn bộ** `docs/dictionary/vi_words.txt`, không chỉ vài từ. Đổi
   cách gõ tiếng Việt thông thường là lỗi, trừ khi đó chính là điều muốn đổi.
3. Chạy `EngineConsistencyTests` và `TypingPipelineTests` lâu hơn mặc định
   ([TESTING.md](TESTING.md#gõ-thử-không-cần-bàn-phím)).
4. Đừng thêm AppKit hay Accessibility vào engine; phần đó thuộc về nơi gọi.

| Muốn | Sửa ở |
| --- | --- |
| cho phép một vần hay âm đầu mới | `PHTVVietnameseSyllable`, và bảng tương ứng trong `PHTVVietnameseData` |
| thêm kiểu gõ | một `PHTVTypingMethod` mới và `VKeyInputType` |
| thêm bảng mã | `vnCodeTable`, độ dài chữ khi xoá ở `PHTVCharacterOutputService` |
| thêm từ vào từ điển | `docs/dictionary/`, rồi sinh lại tệp `.bin` |
| đổi lúc nào trả lại từ tiếng Anh | `…+AsTyped` (đang gõ), `…+WordEnd` (hết từ), kèm `ForeignWordTests` |
