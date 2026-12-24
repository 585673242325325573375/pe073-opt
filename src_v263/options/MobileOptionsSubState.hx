package options;

import backend.Lang;

/**
 * 手机设置页（Mobile Options）
 * 先在 0.7.3 上落地菜单与配置项，控件本体后续按项接入。
 */
class MobileOptionsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = Lang.t('mob_title');
		rpcTitle = 'Mobile Options Menu';

		var option:Option = new Option(Lang.t('mob_enable'), Lang.t('mob_enable_desc'), 'mobileControls', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('mob_mode'), Lang.t('mob_mode_desc'), 'mobileControlMode', 'string',
			['RIGHT_FULL', 'LEFT_FULL', 'HITBOX', 'CUSTOM']);
		addOption(option);

		var option:Option = new Option(Lang.t('mob_alpha'), Lang.t('mob_alpha_desc'), 'mobileControlsAlpha', 'float');
		option.displayFormat = '%v';
		option.scrollSpeed = 0.05;
		option.minValue = 0.2;
		option.maxValue = 1.0;
		option.changeValue = 0.05;
		option.decimals = 2;
		addOption(option);

		var option:Option = new Option(Lang.t('mob_hide_kb'), Lang.t('mob_hide_kb_desc'), 'mobileHideWithKeyboard', 'bool');
		addOption(option);

		super();
	}
}
