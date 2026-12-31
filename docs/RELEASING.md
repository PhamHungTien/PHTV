# Phát hành PHTV

## Nguyên tắc

- `CHANGELOG.md` là nguồn duy nhất cho nội dung GitHub Release và Sparkle.
- Changelog của phiên bản mới phải có trong commit được tag.
- Không tái sử dụng version hoặc build number đã phát hành.
- Bản public gồm hai DMG riêng: Apple Silicon (`arm64`) và Intel (`x86_64`).

## Chuẩn bị release

1. Thêm `## [x.y.z] - YYYY-MM-DD` ngay dưới `Unreleased` trong `CHANGELOG.md`.
2. Chạy toàn bộ gate local:

   ```bash
   scripts/dev.swift metadata-check
   scripts/dev.swift dict-check
   scripts/dev.swift test
   scripts/dev.swift build
   scripts/dev.swift release-build
   scripts/dev.swift analyze
   ```

3. Kiểm tra nội dung GitHub Release sẽ được tạo:

   ```bash
   scripts/tools/release_notes.swift render \
     --version x.y.z \
     --format markdown
   ```

4. Merge/push commit chuẩn bị release vào `main` và chờ CI xanh.
5. Tạo annotated tag trên đúng commit:

   ```bash
   git tag -a vx.y.z -m "PHTV x.y.z"
   git push origin vx.y.z
   ```

Có thể chạy workflow thủ công với version hợp lệ, nhưng commit đang chọn vẫn
phải chứa changelog tương ứng. `publish` mặc định **false** để tạo bản tester đã
ký; chọn **true** để xuất bản GitHub Release/appcast. Chỉ push lên
`main` chưa phải phát hành phiên bản mới. Version/build mặc định trong Xcode
được workflow đồng bộ khi publish appcast; không cần sửa chúng chỉ để thêm
changelog chuẩn bị release.

## Workflow tự động

1. **Verify**: kiểm tra metadata/dictionary và chạy toàn bộ XCTest.
2. **Build**: tạo riêng arm64 và x86_64 bằng Developer ID Application.
3. **Package**: ký nested code, tạo DMG, notarize, staple và kiểm tra Gatekeeper.
4. **Sparkle**: ký EdDSA, giữ tối đa 30 phiên bản gần nhất và chèn HTML được
   render từ changelog.
5. **GitHub Release**: dùng Markdown từ cùng changelog; chỉ public sau khi
   đã tải đủ hai DMG và `SHA256SUMS.txt`.
6. **Publish**: commit hai appcast và đồng bộ version/build mặc định của Xcode
   về `main`.
7. **Homebrew**: PHTV được quản lý trong `Homebrew/homebrew-cask`. Homebrew
   theo dõi tag GitHub chuẩn `vX.Y.Z` để cập nhật cask; kiểm tra phiên bản
   trên `https://formulae.brew.sh/cask/phtv` sau phát hành. Workflow không còn
   ghi vào tap cũ và không tự push vào repo Homebrew.

Các GitHub Action được pin bằng commit SHA. Dependabot theo dõi phiên bản action;
Sparkle được pin bằng exact version trong Xcode project và revision trong
`Package.resolved`.

## Khi nâng Sparkle

Phần tự cập nhật hỏng thì không bản cập nhật nào sửa được nữa, nên mỗi lần đổi
phiên bản Sparkle phải cho PHTV tự cập nhật thật trước khi phát hành:

1. Đọc changelog và security advisories của mọi bản ở giữa. Đổi version trong
   Xcode project, commit cùng `Package.resolved`.
2. Làm ba bản thử ở cấu hình Release (bản Debug tắt cập nhật): bản public hiện tại,
   bản sắp phát hành, và chính bản đó với version/build cao hơn. Mỗi bản có bundle
   ID, thư mục dữ liệu, `SUPublicEDKey` và feed `http://127.0.0.1` riêng, không đăng
   ký mục đăng nhập; tách kiến trúc và ký như bước Build của workflow, bằng một
   danh tính có Team ID.
3. Cho bản public cập nhật lên bản sắp phát hành, rồi bản sắp phát hành lên bản cao
   hơn; cả arm64 và x86_64 (qua Rosetta), trong `/Applications`. macOS 27 thấy bản
   Intel chạy thì hiện thông báo “Yêu cầu cập nhật ứng dụng” dưới tên PHTV: đó là nói
   về bản thử, không phải bản đang cài.
4. Đường tự động: không cửa sổ nào hiện, ứng dụng đang dùng vẫn ở trước, cài đặt còn
   nguyên. Đường bấm tay: cửa sổ đúng ngôn ngữ của PHTV, đóng xong thì gõ tiếp được
   ngay ở ứng dụng cũ.
5. Đường lỗi: mất mạng, DMG không tải được, chữ ký sai, thư mục không ghi được. Bản
   đang dùng phải còn nguyên; tự kiểm tra thì im lặng, người dùng bấm thì được báo.
6. So appcast do `generate_appcast` mới tạo với bản trước, chạy workflow với
   `publish` = false, rồi xoá các bản thử cùng dữ liệu của chúng.

## Secrets cần thiết

- `CERTIFICATES_P12`
- `CERTIFICATE_PASSWORD`
- `APPLE_ID`
- `APPLE_APP_SPECIFIC_PASSWORD`
- `APPLE_TEAM_ID`
- `SPARKLE_PRIVATE_KEY`

Không in secret vào log. Certificate tạm phải nằm trong keychain riêng của job
và luôn được xóa ở bước `if: always()`.

`TAP_REPO_TOKEN` không còn được workflow sử dụng; có thể xoá secret này khỏi
GitHub sau khi chuyển tap. Giữ repo tap cũ với `tap_migrations.json` để người
dùng hiện tại tìm được cask chính thức.

## Xác minh sau phát hành

- Hai DMG có đúng version/build và đúng kiến trúc.
- `codesign --verify --deep --strict` thành công.
- `stapler validate` và `spctl` thành công.
- GitHub Release không phải draft và có đủ hai asset.
- Hai appcast có cùng version/build, description, chữ ký, URL và dung lượng đúng.
- PHTV của bản public trước tự cập nhật lên bản mới và mở lại, không hiện cửa sổ.
- Homebrew cài đúng artifact trên Apple Silicon và Intel.

## Rollback và hotfix

Không sửa hoặc ký lại DMG dưới cùng version/build. Nếu artifact đã public có lỗi:

1. Tạm dừng appcast/Homebrew nếu bản lỗi gây mất dữ liệu hoặc crash nghiêm trọng.
2. Sửa trên `main`, tăng patch version và tạo build number mới.
3. Phát hành hotfix qua đầy đủ verify/sign/notarize gates.
4. Ghi rõ phạm vi ảnh hưởng và hướng khôi phục trong changelog.

Nếu chỉ appcast sai metadata nhưng DMG đúng, sửa appcast, chạy validator và commit
lại feed; không thay đổi `edSignature`, URL hoặc length bằng tay.
