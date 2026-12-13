#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <CepheiPrefs/CepheiPrefs.h>
#if MR_THEME
#import <MysteryexeTools/MysteryexeTools.h>
#endif
#import "../MotionPreferences.h"
#import <QuartzCore/QuartzCore.h>
#include <math.h>

static UIColor *MRAccent(void) {
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits) {
        return traits.userInterfaceStyle == UIUserInterfaceStyleDark
            ? [UIColor colorWithRed:0.36 green:0.81 blue:0.98 alpha:1.0]
            : [UIColor colorWithRed:0.00 green:0.39 blue:0.56 alpha:1.0];
    }];
}

@interface MRRootController : HBListController
@property (nonatomic, strong) UIView *motionHeader;
@property (nonatomic, strong) UIStackView *motionFooter;
@end

@implementation MRRootController
- (void)viewDidLoad {
    [super viewDidLoad];
#if MR_THEME
    MEXApplyAppearance(self, MRAccent());
#endif
    self.title = @"MotionRinger";
    self.table.tintColor = MRAccent();

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, CGRectGetWidth(self.table.bounds), 160)];
    UIView *card = [[UIView alloc] init];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
    card.layer.cornerRadius = 22;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    [header addSubview:card];

    UIImageSymbolConfiguration *symbol = [UIImageSymbolConfiguration configurationWithPointSize:32 weight:UIImageSymbolWeightSemibold];
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"bell.badge.fill" withConfiguration:symbol]];
    icon.tintColor = MRAccent();
    icon.accessibilityElementsHidden = YES;
    [NSLayoutConstraint activateConstraints:@[[icon.heightAnchor constraintEqualToConstant:38]]];
    icon.contentMode = UIViewContentModeScaleAspectFit;

    UILabel *heading = [[UILabel alloc] init];
    heading.text = @"MotionRinger";
    heading.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleTitle1] scaledFontForFont:[UIFont systemFontOfSize:29 weight:UIFontWeightBold]];
    heading.adjustsFontForContentSizeCategory = YES;
    heading.textColor = UIColor.labelColor;
    heading.accessibilityTraits |= UIAccessibilityTraitHeader;
    heading.textAlignment = NSTextAlignmentCenter;
    heading.numberOfLines = 0;

    UILabel *subtitle = [[UILabel alloc] init];
    subtitle.text = @"Ring on the move. Quiet when still.";
    subtitle.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    subtitle.adjustsFontForContentSizeCategory = YES;
    subtitle.textColor = UIColor.secondaryLabelColor;
    subtitle.textAlignment = NSTextAlignmentCenter;
    subtitle.numberOfLines = 0;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[icon, heading, subtitle]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 5;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [card.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:20],
        [card.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-20],
        [card.topAnchor constraintEqualToAnchor:header.topAnchor constant:10],
        [card.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-8],
        [stack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
        [stack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14],
        [stack.topAnchor constraintEqualToAnchor:card.topAnchor constant:18],
        [stack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-18],
    ]];
    self.motionHeader = header;
    self.table.tableHeaderView = header;
    self.motionFooter = [self makeFooter];
    self.table.tableFooterView = self.motionFooter;
}

- (UIStackView *)makeFooter {
    UIStackView *stack = [[UIStackView alloc] initWithFrame:CGRectMake(0, 0, self.table.bounds.size.width, 1)];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 10;
    stack.layoutMarginsRelativeArrangement = YES;
    stack.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(16, 20, 24, 20);
    NSArray *links = [NSArray arrayWithContentsOfURL:[[NSBundle bundleForClass:self.class]
        URLForResource:@"Links" withExtension:@"plist"] error:nil];
    for (NSDictionary *link in links) {
        NSURL *url = [NSURL URLWithString:link[@"url"]];
        if (![url.scheme isEqualToString:@"https"] || !url.host.length) continue;
        NSString *path = [[NSBundle bundleForClass:self.class] pathForResource:link[@"image"] ofType:@"webp"];
        UIImage *image = path ? [UIImage imageWithContentsOfFile:path] : nil;
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        button.accessibilityLabel = link[@"title"];
        button.accessibilityTraits = UIAccessibilityTraitLink;
        button.accessibilityIdentifier = [@"MotionRinger." stringByAppendingString:link[@"image"]];
        if (image.size.width > 0 && image.size.height > 0) {
            [button setImage:image forState:UIControlStateNormal];
            button.imageView.contentMode = UIViewContentModeScaleAspectFit;
            button.contentHorizontalAlignment = UIControlContentHorizontalAlignmentFill;
            button.contentVerticalAlignment = UIControlContentVerticalAlignmentFill;
            button.layer.cornerRadius = 12;
            button.clipsToBounds = YES;
            [button.heightAnchor constraintEqualToAnchor:button.widthAnchor
                                             multiplier:image.size.height / image.size.width].active = YES;
        } else {
            [button setTitle:link[@"title"] forState:UIControlStateNormal];
            [button setTitleColor:MRAccent() forState:UIControlStateNormal];
            [button.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
        }
        [button addAction:[UIAction actionWithHandler:^(__unused UIAction *action) {
            [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
        }] forControlEvents:UIControlEventTouchUpInside];
        [stack addArrangedSubview:button];
    }
    return stack;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    UIView *header = self.motionHeader;
    CGFloat width = CGRectGetWidth(self.table.bounds);
    if (!header || width <= 0) return;
    UIStackView *footer = self.motionFooter;
    if (footer) {
        CGSize size = [footer systemLayoutSizeFittingSize:CGSizeMake(width, UILayoutFittingCompressedSize.height)
                           withHorizontalFittingPriority:UILayoutPriorityRequired
                                 verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
        CGSize target = CGSizeMake(width, ceil(size.height));
        if (!CGSizeEqualToSize(footer.bounds.size, target)) {
            footer.frame = (CGRect){footer.frame.origin, target};
            self.table.tableFooterView = footer;
        }
    }
    CGSize snug = [header systemLayoutSizeFittingSize:CGSizeMake(width, UILayoutFittingCompressedSize.height)
                     withHorizontalFittingPriority:UILayoutPriorityRequired
                           verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
    CGRect frame = CGRectMake(0, 0, width, ceil(snug.height));
    if (self.table.tableHeaderView != header || !CGSizeEqualToSize(header.bounds.size, frame.size)) {
        header.frame = frame;
        self.table.tableHeaderView = header;
    }
}

#if MR_THEME
- (CGFloat)motionSliderHeightInTable:(UITableView *)tableView indexPath:(NSIndexPath *)indexPath {
    NSString *subtitle = [[self specifierAtIndexPath:indexPath] propertyForKey:@"motionSliderDescription"];
    if (!subtitle.length) return 0;
    CGFloat width = CGRectGetWidth(tableView.bounds) - tableView.adjustedContentInset.left
                    - tableView.adjustedContentInset.right - 30.0;
    if (tableView.style == UITableViewStyleInsetGrouped)
        width -= tableView.layoutMargins.left + tableView.layoutMargins.right;
    if (width < 1) width = 280; // The first estimate can precede table layout.
    CGRect text = [subtitle boundingRectWithSize:CGSizeMake(width, CGFLOAT_MAX)
                                          options:NSStringDrawingUsesLineFragmentOrigin
                                       attributes:@{NSFontAttributeName: [UIFont systemFontOfSize:14]}
                                          context:nil];
    // libMystery's title, slider and value stack is 172 pt plus the subtitle and its spacing.
    return 178 + ceil(CGRectGetHeight(text));
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    CGFloat height = [self motionSliderHeightInTable:tableView indexPath:indexPath];
    if (height <= 0) height = MEXPreferredRowHeight(self, tableView, indexPath);
    return height > 0 ? height : [super tableView:tableView heightForRowAtIndexPath:indexPath];
}

- (CGFloat)tableView:(UITableView *)tableView estimatedHeightForRowAtIndexPath:(NSIndexPath *)indexPath {
    CGFloat height = [self motionSliderHeightInTable:tableView indexPath:indexPath];
    if (height <= 0) height = MEXPreferredRowHeight(self, tableView, indexPath);
    return height > 0 ? height : [super tableView:tableView estimatedHeightForRowAtIndexPath:indexPath];
}
#endif

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
        // Supply the libMystery subtitle after Preferences parses the plist.
        for (PSSpecifier *specifier in _specifiers) {
            NSString *subtitle = [specifier propertyForKey:@"motionSliderDescription"];
            if (subtitle.length) [specifier setProperty:subtitle forKey:@"description"];
        }
    }
    return _specifiers;
}
- (id)readPreferenceValue:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    MRSync();
    if ([key isEqualToString:(__bridge NSString *)MR_ENABLED]) return @(MRReadToggle(MR_ENABLED));
    if ([key isEqualToString:(__bridge NSString *)MR_HAPTICS]) return @(MRReadToggle(MR_HAPTICS));
    if ([key isEqualToString:(__bridge NSString *)MR_MOVING_DELAY]) return @(MRReadDelay(MR_MOVING_DELAY,MRMoving));
    if ([key isEqualToString:(__bridge NSString *)MR_STILL_DELAY]) return @(MRReadDelay(MR_STILL_DELAY,MRStill));
    return nil;
}
- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    if (![key isKindOfClass:NSString.class] || ![value isKindOfClass:NSNumber.class]) return;
    CFStringRef pref = (__bridge CFStringRef)key;
    id normalized;
    if (CFEqual(pref, MR_ENABLED) || CFEqual(pref, MR_HAPTICS)) normalized = @([value boolValue]);
    else if (CFEqual(pref, MR_MOVING_DELAY)) normalized = @(MRNormalizeDelay(MRMoving,[value doubleValue]));
    else if (CFEqual(pref, MR_STILL_DELAY)) normalized = @(MRNormalizeDelay(MRStill,[value doubleValue]));
    else return;
    CFPreferencesSetValue(pref, (__bridge CFPropertyListRef)normalized,
        MR_PREFS, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (MRSync()) {
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), MR_CHANGED, NULL, NULL, true);
    }
}
@end
