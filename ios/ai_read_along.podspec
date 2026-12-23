#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint ai_read_along.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'ai_read_along'
  s.version          = '0.5.0'
  s.summary          = 'Speaks text and AI answers with word highlight.'
  s.description      = <<-DESC
Speaks text and streamed AI answers with the voice of the phone,
and reports every spoken word so the app can highlight it.
                       DESC
  s.homepage         = 'https://github.com/MuhammadSaqibHanif/ai_read_along'
  s.license          = { :file => '../LICENSE' }
  s.author           = 'Muhammad Saqib Hanif'
  s.source           = { :path => '.' }
  s.source_files = 'ai_read_along/Sources/ai_read_along/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '12.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'

  # If your plugin requires a privacy manifest, for example if it uses any
  # required reason APIs, update the PrivacyInfo.xcprivacy file to describe your
  # plugin's privacy impact, and then uncomment this line. For more information,
  # see https://developer.apple.com/documentation/bundleresources/privacy_manifest_files
  # s.resource_bundles = {'ai_read_along_privacy' => ['ai_read_along/Sources/ai_read_along/PrivacyInfo.xcprivacy']}
end
