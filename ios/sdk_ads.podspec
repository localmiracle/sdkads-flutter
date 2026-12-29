Pod::Spec.new do |s|
  s.name             = 'sdk_ads'
  s.version          = '0.2.0'
  s.summary          = 'Flutter integration with SDK Ads for iOS.'
  s.homepage         = 'https://sdkads.online/en/developers'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'SDK Ads' => 'https://sdkads.online' }
  s.source           = { :path => '.' }
  s.source_files     = 'sdk_ads/Sources/sdk_ads/**/*.swift'
  s.dependency 'Flutter'
  s.dependency 'SDKAds', '= 0.10.0'
  s.platform = :ios, '15.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.swift_version = '5.9'
end
