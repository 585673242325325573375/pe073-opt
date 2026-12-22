package backend;

enum KeyboardScheme
{
	Solo;
	Duo(first:Bool);
	None;
	Custom;
}
