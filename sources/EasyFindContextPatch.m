#import <AppKit/AppKit.h>
#import <objc/message.h>
#import <objc/runtime.h>

static NSString *const EFContentMatchContextLinesKey = @"EFContentMatchContextLines";
static NSString *const EFContentMatchContextChangedNotification = @"EFContentMatchContextChangedNotification";
static NSString *const EFSnippetSegmentSeparator = @"\x1e";
static const NSInteger EFDefaultContentMatchContextLines = 2;
static const NSInteger EFMinimumContentMatchContextLines = 0;
static const NSInteger EFMaximumContentMatchContextLines = 100;

static NSInteger EFContentMatchContextLines(void);

@interface EFContextSettingsTarget : NSObject <NSComboBoxDelegate>
- (void)contextLinesChanged:(NSControl *)sender;
@end

@implementation EFContextSettingsTarget

- (void)commitContextLinesFromControl:(NSControl *)sender {
    NSInteger contextLines = EFContentMatchContextLines();
    NSString *input = [sender.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSScanner *scanner = [NSScanner scannerWithString:input];
    NSInteger parsedValue = 0;
    if ([scanner scanInteger:&parsedValue] && scanner.isAtEnd) {
        contextLines = MAX(EFMinimumContentMatchContextLines, MIN(parsedValue, EFMaximumContentMatchContextLines));
    }

    sender.stringValue = [NSString stringWithFormat:@"%ld", (long)contextLines];
    NSInteger storedValue = EFContentMatchContextLines();
    if (storedValue == contextLines &&
        [[NSUserDefaults standardUserDefaults] objectForKey:EFContentMatchContextLinesKey] != nil) {
        return;
    }

    [[NSUserDefaults standardUserDefaults] setInteger:contextLines forKey:EFContentMatchContextLinesKey];
    [[NSNotificationCenter defaultCenter] postNotificationName:EFContentMatchContextChangedNotification object:nil];
}

- (void)contextLinesChanged:(NSControl *)sender {
    [self commitContextLinesFromControl:sender];
}

- (void)controlTextDidEndEditing:(NSNotification *)notification {
    NSControl *control = notification.object;
    if ([control.identifier isEqualToString:@"contentMatchContextLines"]) {
        [self commitContextLinesFromControl:control];
    }
}

- (void)comboBoxSelectionDidChange:(NSNotification *)notification {
    NSControl *control = notification.object;
    if ([control.identifier isEqualToString:@"contentMatchContextLines"]) {
        [self commitContextLinesFromControl:control];
    }
}

@end

@interface EFWrappingSnippetTextField : NSTextField
@end

@implementation EFWrappingSnippetTextField

- (void)setFrameSize:(NSSize)newSize {
    if (newSize.width > 0) {
        self.preferredMaxLayoutWidth = newSize.width;
    }
    [super setFrameSize:newSize];
}

@end

static EFContextSettingsTarget *EFSharedContextSettingsTarget;
static IMP EFOriginalGeneralPaneIMP;
static IMP EFOriginalSnippetIMP;
static IMP EFOriginalInspectorLoadViewIMP;
static IMP EFOriginalInspectorDeallocIMP;
static IMP EFOriginalInspectorShowSnippetIMP;
static IMP EFOriginalInspectorHideSnippetIMP;

static NSInteger EFContentMatchContextLines(void) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults objectForKey:EFContentMatchContextLinesKey] == nil) {
        return EFDefaultContentMatchContextLines;
    }
    NSInteger value = [defaults integerForKey:EFContentMatchContextLinesKey];
    return value >= EFMinimumContentMatchContextLines && value <= EFMaximumContentMatchContextLines
        ? value
        : EFDefaultContentMatchContextLines;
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

static const void *EFSegmentedSnippetStackAssociationKey = &EFSegmentedSnippetStackAssociationKey;

static NSView *EFCreateSnippetFrameView(void) {
    Class snippetBoxClass = NSClassFromString(@"EFSnippetBoxView");
    if (snippetBoxClass != Nil) {
        return [[snippetBoxClass alloc] initWithFrame:NSZeroRect];
    }

    NSBox *fallbackBox = [[NSBox alloc] initWithFrame:NSZeroRect];
    fallbackBox.boxType = NSBoxCustom;
    fallbackBox.borderWidth = 1.0;
    fallbackBox.cornerRadius = 6.0;
    fallbackBox.borderColor = NSColor.separatorColor;
    fallbackBox.fillColor = [NSColor.controlBackgroundColor colorWithAlphaComponent:0.5];
    fallbackBox.titlePosition = NSNoTitle;
    return fallbackBox;
}

static NSStackView *EFSegmentedSnippetStack(id inspector, NSView *snippetBox) {
    NSStackView *snippetStack = objc_getAssociatedObject(inspector, EFSegmentedSnippetStackAssociationKey);
    if (snippetStack != nil) {
        return snippetStack;
    }

    NSStackView *parentStack = [snippetBox.superview isKindOfClass:NSStackView.class]
        ? (NSStackView *)snippetBox.superview
        : nil;
    if (parentStack == nil) {
        return nil;
    }

    snippetStack = [[NSStackView alloc] initWithFrame:NSZeroRect];
    snippetStack.identifier = @"contentMatchSegmentedSnippet";
    snippetStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    snippetStack.alignment = NSLayoutAttributeLeading;
    snippetStack.distribution = NSStackViewDistributionFill;
    snippetStack.spacing = 8.0;
    snippetStack.detachesHiddenViews = YES;
    snippetStack.hidden = YES;
    snippetStack.translatesAutoresizingMaskIntoConstraints = NO;

    NSUInteger snippetBoxIndex = [parentStack.arrangedSubviews indexOfObject:snippetBox];
    if (snippetBoxIndex == NSNotFound) {
        return nil;
    }
    [parentStack insertArrangedSubview:snippetStack atIndex:snippetBoxIndex + 1];
    [snippetStack.widthAnchor constraintEqualToAnchor:parentStack.widthAnchor constant:-28.0].active = YES;
    [snippetStack.leadingAnchor constraintEqualToAnchor:parentStack.leadingAnchor constant:14.0].active = YES;
    objc_setAssociatedObject(inspector, EFSegmentedSnippetStackAssociationKey, snippetStack, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return snippetStack;
}

static NSArray<NSAttributedString *> *EFSplitAttributedSnippet(NSAttributedString *attributedSnippet) {
    NSString *snippet = attributedSnippet.string;
    NSArray<NSString *> *parts = [snippet componentsSeparatedByString:EFSnippetSegmentSeparator];
    NSMutableArray<NSAttributedString *> *sections = [NSMutableArray arrayWithCapacity:parts.count];
    NSUInteger location = 0;
    for (NSString *part in parts) {
        if (part.length > 0) {
            [sections addObject:[attributedSnippet attributedSubstringFromRange:NSMakeRange(location, part.length)]];
        }
        location += part.length + EFSnippetSegmentSeparator.length;
    }
    return sections;
}

static BOOL EFDisplaySegmentedSnippet(id inspector) {
    NSTextField *snippetField = nil;
    NSView *snippetBox = nil;
    @try {
        snippetField = [inspector valueForKey:@"snippetField"];
        snippetBox = [inspector valueForKey:@"snippetBox"];
    } @catch (__unused NSException *exception) {
        return NO;
    }
    if (![snippetField isKindOfClass:NSTextField.class] || snippetBox == nil) {
        return NO;
    }

    NSStackView *snippetStack = EFSegmentedSnippetStack(inspector, snippetBox);
    if (snippetStack == nil) {
        return NO;
    }

    for (NSView *arrangedView in snippetStack.arrangedSubviews.copy) {
        [snippetStack removeArrangedSubview:arrangedView];
        [arrangedView removeFromSuperview];
    }

    NSArray<NSAttributedString *> *sections = EFSplitAttributedSnippet(snippetField.attributedStringValue);
    if (sections.count == 0) {
        snippetStack.hidden = YES;
        return NO;
    }

    for (NSAttributedString *section in sections) {
        NSView *segmentBox = EFCreateSnippetFrameView();
        segmentBox.identifier = @"contentMatchSnippetSegment";
        segmentBox.translatesAutoresizingMaskIntoConstraints = NO;

        EFWrappingSnippetTextField *sectionField = [[EFWrappingSnippetTextField alloc] initWithFrame:NSZeroRect];
        sectionField.translatesAutoresizingMaskIntoConstraints = NO;
        sectionField.attributedStringValue = section;
        sectionField.editable = NO;
        sectionField.selectable = YES;
        sectionField.bordered = NO;
        sectionField.bezeled = NO;
        sectionField.drawsBackground = NO;
        sectionField.focusRingType = NSFocusRingTypeNone;
        sectionField.usesSingleLineMode = NO;
        sectionField.maximumNumberOfLines = 0;
        sectionField.lineBreakMode = NSLineBreakByWordWrapping;
        sectionField.cell.wraps = YES;
        sectionField.cell.scrollable = NO;
        sectionField.cell.truncatesLastVisibleLine = NO;
        sectionField.preferredMaxLayoutWidth = 252.0;
        [segmentBox addSubview:sectionField];

        [NSLayoutConstraint activateConstraints:@[
            [sectionField.leadingAnchor constraintEqualToAnchor:segmentBox.leadingAnchor constant:10.0],
            [sectionField.trailingAnchor constraintEqualToAnchor:segmentBox.trailingAnchor constant:-10.0],
            [sectionField.topAnchor constraintEqualToAnchor:segmentBox.topAnchor constant:8.0],
            [sectionField.bottomAnchor constraintEqualToAnchor:segmentBox.bottomAnchor constant:-8.0],
        ]];

        [snippetStack addArrangedSubview:segmentBox];
        [segmentBox.widthAnchor constraintEqualToAnchor:snippetStack.widthAnchor].active = YES;
    }

    snippetBox.hidden = YES;
    snippetStack.hidden = NO;
    [snippetStack invalidateIntrinsicContentSize];
    [snippetStack.superview invalidateIntrinsicContentSize];
    return YES;
}

static void EFInspectorShowSnippet(id self, SEL _cmd, NSString *snippet, NSArray *ranges) {
    ((void (*)(id, SEL, id, id))EFOriginalInspectorShowSnippetIMP)(self, _cmd, snippet, ranges);
    EFDisplaySegmentedSnippet(self);
}

static void EFInspectorHideSnippet(id self, SEL _cmd) {
    ((void (*)(id, SEL))EFOriginalInspectorHideSnippetIMP)(self, _cmd);
    NSStackView *snippetStack = objc_getAssociatedObject(self, EFSegmentedSnippetStackAssociationKey);
    snippetStack.hidden = YES;
}

static void EFInspectorContextChanged(id self, SEL _cmd, NSNotification *notification) {
    (void)_cmd;
    (void)notification;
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
    NSComboBox *contextLinesInput = [[NSComboBox alloc] initWithFrame:NSZeroRect];
    [contextLinesInput addItemsWithObjectValues:@[@"0", @"1", @"2", @"3", @"5", @"10"]];
    contextLinesInput.stringValue = [NSString stringWithFormat:@"%ld", (long)EFContentMatchContextLines()];
    contextLinesInput.editable = YES;
    contextLinesInput.selectable = YES;
    contextLinesInput.completes = NO;
    contextLinesInput.numberOfVisibleItems = 6;
    contextLinesInput.hasVerticalScroller = YES;
    contextLinesInput.identifier = @"contentMatchContextLines";
    contextLinesInput.target = EFSharedContextSettingsTarget;
    contextLinesInput.action = @selector(contextLinesChanged:);
    contextLinesInput.delegate = EFSharedContextSettingsTarget;
    contextLinesInput.cell.sendsActionOnEndEditing = YES;
    contextLinesInput.toolTip = @"输入 0 到 100，应用于每处匹配行上方和下方";
    [contextLinesInput.widthAnchor constraintEqualToConstant:76.0].active = YES;

    NSView *row = ((id (*)(id, SEL, id, id))objc_msgSend)(
        self,
        sel_registerName("labeled:control:"),
        @"内容匹配上下文（上下各）：",
        contextLinesInput
    );
    if (row == nil) {
        NSTextField *label = [NSTextField labelWithString:@"内容匹配上下文（上下各）："];
        NSTextField *unitLabel = [NSTextField labelWithString:@"行"];
        row = [NSStackView stackViewWithViews:@[label, contextLinesInput, unitLabel]];
        ((NSStackView *)row).orientation = NSUserInterfaceLayoutOrientationHorizontal;
        ((NSStackView *)row).alignment = NSLayoutAttributeCenterY;
        ((NSStackView *)row).spacing = 8;
    } else if ([row isKindOfClass:NSStackView.class]) {
        [((NSStackView *)row) addArrangedSubview:[NSTextField labelWithString:@"行"]];
    }
    row.identifier = @"contentMatchContextLinesRow";
    [resultsSection addArrangedSubview:row];
    [pane invalidateIntrinsicContentSize];
    return pane;
}

static NSRange EFContextRangeForMatch(NSString *text, NSRange matchRange, NSInteger contextLines) {
    NSRange matchedLineRange = [text lineRangeForRange:matchRange];
    NSUInteger start = matchedLineRange.location;
    NSUInteger end = NSMaxRange(matchedLineRange);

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

    return NSMakeRange(start, end - start);
}

static NSArray<NSValue *> *EFMergedContextRanges(NSString *text, NSArray<NSValue *> *matches, NSInteger contextLines) {
    NSMutableArray<NSValue *> *contextRanges = [NSMutableArray arrayWithCapacity:matches.count];
    for (NSValue *matchValue in matches) {
        NSRange matchRange = matchValue.rangeValue;
        if (matchRange.location == NSNotFound || NSMaxRange(matchRange) > text.length) {
            continue;
        }
        [contextRanges addObject:[NSValue valueWithRange:EFContextRangeForMatch(text, matchRange, contextLines)]];
    }
    [contextRanges sortUsingComparator:^NSComparisonResult(NSValue *leftValue, NSValue *rightValue) {
        NSRange leftRange = leftValue.rangeValue;
        NSRange rightRange = rightValue.rangeValue;
        if (leftRange.location < rightRange.location) {
            return NSOrderedAscending;
        }
        if (leftRange.location > rightRange.location) {
            return NSOrderedDescending;
        }
        return NSOrderedSame;
    }];

    NSMutableArray<NSValue *> *mergedRanges = [NSMutableArray array];
    for (NSValue *contextValue in contextRanges) {
        NSRange contextRange = contextValue.rangeValue;
        NSRange previousRange = mergedRanges.lastObject.rangeValue;
        if (mergedRanges.count > 0 && NSMaxRange(previousRange) >= contextRange.location) {
            NSUInteger mergedEnd = MAX(NSMaxRange(previousRange), NSMaxRange(contextRange));
            mergedRanges[mergedRanges.count - 1] = [NSValue valueWithRange:NSMakeRange(previousRange.location, mergedEnd - previousRange.location)];
        } else {
            [mergedRanges addObject:contextValue];
        }
    }
    return mergedRanges;
}

static id EFContentSnippetForFile(id self, SEL _cmd, NSURL *url, NSArray **matchRanges) {
    (void)_cmd;
    NSString *text = ((id (*)(id, SEL, id))objc_msgSend)(self, sel_registerName("readTextAtURL:"), url);
    if (text.length == 0) {
        if (matchRanges) {
            *matchRanges = @[];
        }
        return nil;
    }

    NSArray<NSValue *> *matches = ((id (*)(id, SEL, id))objc_msgSend)(
        self,
        sel_registerName("matchRangesInSnippet:"),
        text
    );
    if (matches.count == 0) {
        NSRange firstMatch = ((NSRange (*)(id, SEL, id))objc_msgSend)(
            self,
            sel_registerName("firstMatchInText:"),
            text
        );
        if (firstMatch.location != NSNotFound) {
            matches = @[[NSValue valueWithRange:firstMatch]];
        }
    }
    if (matches.count == 0) {
        if (matchRanges) {
            *matchRanges = @[];
        }
        return nil;
    }

    NSArray<NSValue *> *contextRanges = EFMergedContextRanges(text, matches, EFContentMatchContextLines());
    NSMutableString *snippet = [NSMutableString string];
    for (NSUInteger index = 0; index < contextRanges.count; index += 1) {
        NSRange contextRange = contextRanges[index].rangeValue;
        NSString *body = [text substringWithRange:contextRange];
        while ([body hasSuffix:@"\n"] || [body hasSuffix:@"\r"]) {
            body = [body substringToIndex:body.length - 1];
        }

        if (index > 0) {
            [snippet appendString:EFSnippetSegmentSeparator];
        }
        if (contextRange.location > 0) {
            [snippet appendString:@"…"];
        }
        [snippet appendString:body];
        if (NSMaxRange(contextRange) < text.length) {
            [snippet appendString:@"…"];
        }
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

        Method showSnippetMethod = class_getInstanceMethod(inspectorClass, sel_registerName("showSnippet:ranges:"));
        if (showSnippetMethod != NULL) {
            EFOriginalInspectorShowSnippetIMP = method_getImplementation(showSnippetMethod);
            class_replaceMethod(
                inspectorClass,
                sel_registerName("showSnippet:ranges:"),
                (IMP)EFInspectorShowSnippet,
                method_getTypeEncoding(showSnippetMethod)
            );
        }

        Method hideSnippetMethod = class_getInstanceMethod(inspectorClass, sel_registerName("hideSnippet"));
        if (hideSnippetMethod != NULL) {
            EFOriginalInspectorHideSnippetIMP = method_getImplementation(hideSnippetMethod);
            class_replaceMethod(
                inspectorClass,
                sel_registerName("hideSnippet"),
                (IMP)EFInspectorHideSnippet,
                method_getTypeEncoding(hideSnippetMethod)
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
