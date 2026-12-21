// ViewController.m — WKWebView shell with a native file bridge.
//
// The web page talks to the native side through the `appBridge` message
// handler. Files are stored under the app sandbox Documents/songs directory,
// which survives reloads, cold starts and reinstalls (unlike web-view storage).
//
// Message protocol (web -> native):
//   { reqId, action:"save",    id, name, artist, mime, data:<base64> }
//   { reqId, action:"load",    id }
//   { reqId, action:"exists",   id }
//   { reqId, action:"list" }
//   { reqId, action:"delete",   id }
//
// Native -> web:
//   window.__bridgeReply(reqId, { ok, ... })

#import "ViewController.h"
#import <WebKit/WebKit.h>
#import <UIKit/UIKit.h>

@interface ViewController () <WKNavigationDelegate, WKScriptMessageHandler>
@property (strong, nonatomic) WKWebView *webView;
@end

@implementation ViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];

    WKWebViewConfiguration *config = [[WKWebViewConfiguration alloc] init];
    config.allowsInlineMediaPlayback = YES;

    WKPreferences *prefs = [[WKPreferences alloc] init];
    prefs.javaScriptEnabled = YES;
    prefs.javaScriptCanOpenWindowsAutomatically = YES;
    config.preferences = prefs;

    WKUserContentController *uc = [[WKUserContentController alloc] init];
    [uc addScriptMessageHandler:self name:@"appBridge"];
    config.userContentController = uc;

    self.webView = [[WKWebView alloc] initWithFrame:self.view.bounds configuration:config];
    self.webView.navigationDelegate = self;
    self.webView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.webView.scrollView.bounces = NO;
    [self.view addSubview:self.webView];

    [self loadEntryPoint];
}

- (void)loadEntryPoint {
    NSURL *entryURL = [[NSBundle mainBundle] URLForResource:@"index"
                                                withExtension:@"html"
                                                 subdirectory:@"www"];
    if (!entryURL) {
        NSLog(@"MusicShell: entry point www/index.html not found");
        return;
    }
    NSURL *wwwFolder = [entryURL URLByDeletingLastPathComponent];
    [self.webView loadFileURL:entryURL allowingReadAccessToURL:wwwFolder];
}

- (void)webView:(WKWebView *)webView decidePolicyForNavigationAction:(WKNavigationAction *)navigationAction decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler {
    decisionHandler(WKNavigationActionPolicyAllow);
}

#pragma mark - Sandbox songs directory

- (NSString *)songsDir {
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *docs = [paths firstObject];
    NSString *songs = [docs stringByAppendingPathComponent:@"songs"];
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:songs]) {
        [fm createDirectoryAtPath:songs withIntermediateDirectories:YES attributes:nil error:nil];
    }
    return songs;
}

// File names only keep [A-Za-z0-9-_]; everything else becomes "_".
- (NSString *)safeName:(NSString *)raw {
    NSCharacterSet *ok = [NSCharacterSet alphanumericCharacterSet];
    NSMutableString *s = [NSMutableString string];
    for (NSUInteger i = 0; i < raw.length; i++) {
        unichar c = [raw characterAtIndex:i];
        if ([ok characterIsMember:c] || c == '-' || c == '_') {
            [s appendFormat:@"%C", c];
        } else {
            [s appendString:@"_"];
        }
    }
    return s.length ? [s copy] : @"x";
}

#pragma mark - Bridge reply

- (NSString *)jsonString:(id)object {
    NSData *d = [NSJSONSerialization dataWithJSONObject:object options:0 error:nil];
    return d ? [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] : @"null";
}

- (void)reply:(NSString *)reqId payload:(NSDictionary *)payload {
    if (!reqId.length) return;
    NSString *js = [NSString stringWithFormat:
                    @"window.__bridgeReply && window.__bridgeReply(%@, %@);",
                    [self jsonString:reqId], [self jsonString:payload]];
    [self.webView evaluateJavaScript:js completionHandler:nil];
}

#pragma mark - WKScriptMessageHandler

- (void)userContentController:(WKUserContentController *)userContentController
      didReceiveScriptMessage:(WKScriptMessage *)message {
    if (![message.name isEqualToString:@"appBridge"]) return;
    NSDictionary *body = [message.body isKindOfClass:[NSDictionary class]] ? message.body : nil;
    if (!body) return;

    NSString *reqId = body[@"reqId"] ?: @"";
    NSString *action = body[@"action"] ?: @"";
    NSString *sid = body[@"id"] ?: @"";
    NSString *songs = [self songsDir];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *base = [self safeName:sid];

    if ([action isEqualToString:@"save"]) {
        NSData *data = [[NSData alloc] initWithBase64EncodedString:(body[@"data"] ?: @"") options:0];
        NSString *audioPath = [songs stringByAppendingPathComponent:[base stringByAppendingPathExtension:@"dat"]];
        BOOL ok = data && [data writeToFile:audioPath atomically:YES];

        NSMutableDictionary *meta = [NSMutableDictionary dictionary];
        meta[@"id"] = sid;
        meta[@"name"] = body[@"name"] ?: @"";
        meta[@"artist"] = body[@"artist"] ?: @"";
        meta[@"mime"] = body[@"mime"] ?: @"audio/mpeg";
        meta[@"size"] = @(data.length);
        NSData *mjson = [NSJSONSerialization dataWithJSONObject:meta options:0 error:nil];
        [mjson writeToFile:[songs stringByAppendingPathComponent:[base stringByAppendingPathExtension:@"json"]] atomically:YES];

        [self reply:reqId payload:@{ @"ok": @(ok), @"size": @(data.length) }];
    } else if ([action isEqualToString:@"load"]) {
        NSString *audioPath = [songs stringByAppendingPathComponent:[base stringByAppendingPathExtension:@"dat"]];
        NSData *data = [NSData dataWithContentsOfFile:audioPath];
        if (!data) {
            [self reply:reqId payload:@{ @"ok": @NO }];
            return;
        }
        NSDictionary *meta = nil;
        NSString *mPath = [songs stringByAppendingPathComponent:[base stringByAppendingPathExtension:@"json"]];
        if ([fm fileExistsAtPath:mPath]) {
            meta = [NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:mPath] options:0 error:nil];
        }
        NSMutableDictionary *p = [NSMutableDictionary dictionary];
        p[@"ok"] = @YES;
        p[@"data"] = [data base64EncodedStringWithOptions:0];
        p[@"size"] = @(data.length);
        p[@"name"] = meta[@"name"] ?: @"";
        p[@"artist"] = meta[@"artist"] ?: @"";
        p[@"mime"] = meta[@"mime"] ?: @"audio/mpeg";
        [self reply:reqId payload:p];
    } else if ([action isEqualToString:@"exists"]) {
        NSString *audioPath = [songs stringByAppendingPathComponent:[base stringByAppendingPathExtension:@"dat"]];
        BOOL ex = [fm fileExistsAtPath:audioPath];
        [self reply:reqId payload:@{ @"ok": @YES, @"exists": @(ex) }];
    } else if ([action isEqualToString:@"list"]) {
        NSMutableArray *ids = [NSMutableArray array];
        NSDirectoryEnumerator *en = [fm enumeratorAtPath:songs];
        for (NSString *fn in en) {
            if (![[fn pathExtension] isEqualToString:@"json"]) continue;
            NSData *d = [NSData dataWithContentsOfFile:[songs stringByAppendingPathComponent:fn]];
            NSDictionary *m = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
            if (m[@"id"]) [ids addObject:m[@"id"]];
        }
        [self reply:reqId payload:@{ @"ok": @YES, @"ids": ids }];
    } else if ([action isEqualToString:@"delete"]) {
        [fm removeItemAtPath:[songs stringByAppendingPathComponent:[base stringByAppendingPathExtension:@"dat"]] error:nil];
        [fm removeItemAtPath:[songs stringByAppendingPathComponent:[base stringByAppendingPathExtension:@"json"]] error:nil];
        [self reply:reqId payload:@{ @"ok": @YES }];
    } else {
        [self reply:reqId payload:@{ @"ok": @NO, @"error": @"unknown action" }];
    }
}

@end
