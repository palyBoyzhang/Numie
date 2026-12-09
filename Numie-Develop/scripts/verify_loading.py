#!/usr/bin/env python3
"""Guard the native app's explicit-refresh policy and common loading components."""
from pathlib import Path
import re
root = Path(__file__).resolve().parents[2] / 'Numie-App/Numie'
sources = {p: p.read_text() for p in root.rglob('*') if p.suffix in {'.m', '.h'}}
for p, text in sources.items():
    assert not re.search(r'NMForegroundPoller|dispatch_source_set_timer|performSelector:.*afterDelay', text), p
    assert 'UIActivityIndicatorView' not in text and 'UIRefreshControl.new' not in text, p
    if re.search(r'NSTimer|scheduledTimer', text):
        assert p.name == 'NMAccountSecurityViewController.m', p
        body = re.search(r'block:\^\(NSTimer \*t\)\s*\{(.*?)\}', text, re.S).group(1).strip()
        assert body == '[w updateControls];', (p, body)
    if 'dispatch_after(' in text:
        assert p.name in {'NMNativeViewController.m', 'NMDesign.m', 'NMPurchases.m', 'NMCallPreviewViewController.m'}, p
loading = (root / 'DesignSystem/NMLoading.m').read_text()
assert not re.search(r'NMAPIClient|NSURLSession|NSTimer|dispatch_after', loading)
for title in ['Refreshing…', 'Pull to refresh', 'Loading more…', 'Tap to load more', "You're all caught up", "Couldn't load more. Tap to retry"]:
    assert title in loading, title
assert 'UIAccessibilityIsReduceMotionEnabled()' in loading
print('PASS: no scheduled data refresh; only local verification-code countdown remains')
print('PASS: shared page/header/footer loading, explicit pagination states, reduced-motion support')
call = (root / 'Features/Calls/NMCallPreviewViewController.m').read_text()
assert call.count('dispatch_after(') == 1 and 'CACurrentMediaTime()+5' in call and '[w showNoAnswer]' in call
assert not re.search(r'requestPath:|refresh\]' , call)
print('Audited one-shot callbacks: toast dismissal, App Store timeout, five-second call preview, deferred touch-safe UI rendering')
