#import <AppKit/AppKit.h>
#import <objc/message.h>
#import <objc/runtime.h>

static NSString *const EFContentMatchContextLinesKey = @"EFContentMatchContextLines";
static NSString *const EFContentMatchContextChangedNotification = @"EFContentMatchContextChangedNotification";
static const NSInteger EFDefaultContentMatchContextLines = 2;

@interface EFContextSettingsTarget : NSObject
- (void)contextLinesChanged:(NSPopUpButton *)sender;
@end

@implementation EFContextSettingsTarget

- (void)contextLinesChanged:(NSPopUpButton *)sender {
    NSInteger contextLines = sender.selectedItem.tag;
    [[NSUserDefaults standardUserDefaults] setInteger:contextLines forKey:EFContentMatchContextLinesKey];
    [[NSNotificationCenter defaultCenter] postNotificationName:EFContentMatchContextChangedNotification object:nil];
}

@end

static EFContextSettingsTarget *EFSharedContextSettingsTarget;
static IMP EFOriginalGeneralPaneIMP;
static IMP EFOriginalSnippetIMP;
static IMP EFOriginalInspectorLoadViewIMP;
static IMP EFOriginalInspectorDeallocIMP;

static NSInteger EFContentMatchContextLines(void) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults objectForKey:EFContentMatchContextLinesKey] == nil) {
        return EFDefaultContentMatchContextLines;
    }
    NSInteger value = [defaults integerForKey:EFContentMatchContextLinesKey];
    return value >= 0 && value <= 10 ? value : EFDefaultContentMatchContextLines;
}

static void EFConfigureSnippetField(id inspector) {
    NSTextField *snippetField = nil;
    @try {
        snippetField = [inspector valueForKey:@"snippetField"];
    } @catch (__unused NSException *exception) {
        return;
    }
    if (![snippetField isKindOfClass:NSTextField.class]) {
        return;
    }

    snippetField.usesSingleLineMode = NO;
    snippetField.maximumNumberOfLines = 0;
    snippetField.lineBreakMode = NSLineBreakByWordWrapping;
    snippetField.cell.wraps = YES;
    snippetField.cell.scrollable = NO;
    snippetField.cell.truncatesLastVisibleLine = NO;
}

static void EFInspectorContextChanged(id self, SEL _cmd, NSNotification *notification) {
    SEL refreshSelector = sel_registerName("refreshSnippet");
    if ([self respondsToSelector:refreshSelector]) {
        ((void (*)(id, SEL))objc_msgSend)(self, refreshSelector);
    }
}

static void EFInspectorLoadView(id self, SEL _cmd) {
    ((void (*)(id, SEL))EFOriginalInspectorLoadViewIMP)(self, _cmd);
    EFConfigureSnippetField(self);
    [[NSNotificationCenter defaultCenter] addObserver:self
                                              selector:@selector(ef_contextMatchChanged:)
                                                  name:EFContentMatchContextChangedNotification
                                                object:nil];
}

static void EFInspectorDealloc(id self, SEL _cmd) {
    [[NSNotificationCenter defaultCenter] removeObserver:self
                                                    name:EFContentMatchContextChangedNotification
                                                  object:nil];
    ((void (*)(id, SEL))EFOriginalInspectorDeallocIMP)(self, _cmd);
}

static NSView *EFGeneralPane(id self, SEL _cmd) {
    NSStackView *pane = (NSStackView *)((NSView * (*)(id, SEL))EFOriginalGeneralPaneIMP)(self, _cmd);
    if (![pane isKindOfClass:NSStackView.class] || pane.arrangedSubviews.count < 3) {
        return pane;
    }
    NSStackView *resultsSection = (NSStackView *)pane.arrangedSubviews[2];
    for (NSView *arrangedView in resultsSection.arrangedSubviews) {
        if ([arrangedView.identifier isEqualToString:@"contentMatchContextLinesRow"]) {
            return pane;
        }
    }
    NSPopUpButton *popup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    NSArray<NSString *> *titles = @[
        @"仅匹配行",
        @"上下各 1 行",
        @"上下各 2 行",
        @"上下各 3 行",
        @"上下各 5 行",
        @"上下各 10 行",
    ];
    NSArray<NSNumber *> *values = @[@0, @1, @2, @3, @5, @10];
    [popup addItemsWithTitles:titles];
    for (NSUInteger index = 0; index < values.count; index += 1) {
        popup.itemArray[index].tag = values[index].integerValue;
        if (values[index].integerValue == EFContentMatchContextLines()) {
            [popup selectItemAtIndex:index];
        }
    }
    popup.identifier = @"contentMatchContextLines";
    popup.target = EFSharedContextSettingsTarget;
    popup.action = @selector(contextLinesChanged:);
    [popup.widthAnchor constraintGreaterThanOrEqualToConstant:140].active = YES;

    NSView *row = ((id (*)(id, SEL, id, id))objc_msgSend)(
        self,
        sel_registerName("labeled:control:"),
        @"内容匹配上下文：",
        popup
    );
    if (row == nil) {
        NSTextField *label = [NSTextField labelWithString:@"内容匹配上下文："];
        row = [NSStackView stackViewWithViews:@[label, popup]];
        ((NSStackView *)row).orientation = NSUserInterfaceLayoutOrientationHorizontal;
        ((NSStackView *)row).alignment = NSLayoutAttributeCenterY;
        ((NSStackView *)row).spacing = 8;
    }
    row.identifier = @"contentMatchContextLinesRow";
    [resultsSection addArrangedSubview:row];
    [pane invalidateIntrinsicContentSize];
    return pane;
}

static id EFContentSnippetForFile(id self, SEL _cmd, NSURL *url, NSArray **matchRanges) {
    NSString *text = ((id (*)(id, SEL, id))objc_msgSend)(self, sel_registerName("readTextAtURL:"), url);
    if (text.length == 0) {
        if (matchRanges) {
            *matchRanges = @[];
        }
        return nil;
    }

    NSRange firstMatch = ((NSRange (*)(id, SEL, id))objc_msgSend)(
        self,
        sel_registerName("firstMatchInText:"),
        text
    );
    if (firstMatch.location == NSNotFound) {
        if (matchRanges) {
            *matchRanges = @[];
        }
        return nil;
    }

    NSRange matchedLineRange = [text lineRangeForRange:NSMakeRange(firstMatch.location, 0)];
    NSUInteger start = matchedLineRange.location;
    NSUInteger end = NSMaxRange(matchedLineRange);
    NSInteger contextLines = EFContentMatchContextLines();

    for (NSInteger line = 0; line < contextLines && start > 0; line += 1) {
        NSRange previousLine = [text lineRangeForRange:NSMakeRange(start - 1, 1)];
        if (NSMaxRange(previousLine) > start) {
            break;
        }
        start = previousLine.location;
    }

    for (NSInteger line = 0; line < contextLines && end < text.length; line += 1) {
        NSRange nextLine = [text lineRangeForRange:NSMakeRange(end, 0)];
        if (nextLine.length == 0 || nextLine.location < end) {
            break;
        }
        end = NSMaxRange(nextLine);
    }

    BOOL hasPreviousContext = start > 0;
    BOOL hasNextContext = end < text.length;
    NSString *body = [text substringWithRange:NSMakeRange(start, end - start)];
    while ([body hasSuffix:@"\n"] || [body hasSuffix:@"\r"]) {
        body = [body substringToIndex:body.length - 1];
    }
    NSMutableString *snippet = [NSMutableString string];
    if (hasPreviousContext) {
        [snippet appendString:@"…"];
    }
    [snippet appendString:body];
    if (hasNextContext) {
        [snippet appendString:@"…"];
    }

    if (matchRanges) {
        *matchRanges = ((id (*)(id, SEL, id))objc_msgSend)(
            self,
            sel_registerName("matchRangesInSnippet:"),
            snippet
        );
    }
    return snippet;
}

static void EFInstallRuntimePatch(void) {
    Class preferencesClass = NSClassFromString(@"EFPreferencesWindowController");
    if (preferencesClass != Nil) {
        Method generalPaneMethod = class_getInstanceMethod(preferencesClass, sel_registerName("generalPane"));
        if (generalPaneMethod != NULL) {
            EFOriginalGeneralPaneIMP = method_getImplementation(generalPaneMethod);
            class_replaceMethod(
                preferencesClass,
                sel_registerName("generalPane"),
                (IMP)EFGeneralPane,
                method_getTypeEncoding(generalPaneMethod)
            );
        }
    }

    Class inspectorClass = NSClassFromString(@"EFInspectorViewController");
    if (inspectorClass != Nil) {
        Method loadViewMethod = class_getInstanceMethod(inspectorClass, sel_registerName("loadView"));
        if (loadViewMethod != NULL) {
            EFOriginalInspectorLoadViewIMP = method_getImplementation(loadViewMethod);
            class_replaceMethod(
                inspectorClass,
                sel_registerName("loadView"),
                (IMP)EFInspectorLoadView,
                method_getTypeEncoding(loadViewMethod)
            );
        }

        Method deallocMethod = class_getInstanceMethod(inspectorClass, sel_registerName("dealloc"));
        if (deallocMethod != NULL) {
            EFOriginalInspectorDeallocIMP = method_getImplementation(deallocMethod);
            class_replaceMethod(
                inspectorClass,
                sel_registerName("dealloc"),
                (IMP)EFInspectorDealloc,
                method_getTypeEncoding(deallocMethod)
            );
        }

        class_addMethod(
            inspectorClass,
            sel_registerName("ef_contextMatchChanged:"),
            (IMP)EFInspectorContextChanged,
            "v@:@"
        );
    }

    Class snippetClass = NSClassFromString(@"EFContentSnippet");
    if (snippetClass != Nil) {
        Method snippetMethod = class_getInstanceMethod(
            snippetClass,
            sel_registerName("snippetForFileAtURL:matchRanges:")
        );
        if (snippetMethod != NULL) {
            EFOriginalSnippetIMP = method_getImplementation(snippetMethod);
            class_replaceMethod(
                snippetClass,
                sel_registerName("snippetForFileAtURL:matchRanges:"),
                (IMP)EFContentSnippetForFile,
                method_getTypeEncoding(snippetMethod)
            );
        }
    }
}

__attribute__((constructor))
static void EFContextPatchInitialize(void) {
    EFSharedContextSettingsTarget = [[EFContextSettingsTarget alloc] init];
    EFInstallRuntimePatch();
}
