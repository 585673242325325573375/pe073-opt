package backend;

typedef WeekFile =
{
  // JSON variables
  var songs:Array<Dynamic>;
  var weekCharacters:Array<String>;
  var weekBackground:String;
  var weekBefore:String;
  var storyName:String;
  var weekName:String;
  var freeplayColor:Array<Int>;
  var startUnlocked:Bool;
  var ?hiddenUntilUnlocked:Null<Bool>;
  var hideStoryMode:Bool;
  var hideFreeplay:Bool;
  var ?difficulties:String;
}
