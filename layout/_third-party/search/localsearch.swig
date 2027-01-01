{% if theme.local_search.enable %}
  <script type="text/javascript">
    window.addEventListener('DOMContentLoaded', function() {
    // Popup Window;
    var isfetched = false;
    var isXml = true;
    // Search DB path;
    var search_path = "{{ config.search.path }}";
    if (search_path.length === 0) {
      search_path = "search.xml";
    } else if (/json$/i.test(search_path)) {
      isXml = false;
    }
    var path = "{{ config.root }}" + search_path;

    var escapeHtml = function(str) {
      return String(str)
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;')
        .replace(/'/g, '&#39;');
    };

    var onPopupClose = function () {
      $('.popup').hide();
      $('#local-search-input').val('');
      $('.search-result-list').remove();
      $('#no-result').remove();
      $(".local-search-pop-overlay").remove();
      $('body').css('overflow', '');
    };

    function proceedsearch(initialQuery) {
      $(".local-search-pop-overlay").remove();
      $("body")
        .append('<div class="search-popup-overlay local-search-pop-overlay"></div>')
        .css('overflow', 'hidden');
      $('.search-popup-overlay').click(onPopupClose);
      $('.popup').show();
      var $localSearchInput = $('#local-search-input');
      $localSearchInput.attr("autocapitalize", "none");
      $localSearchInput.attr("autocorrect", "off");
      $localSearchInput.focus();
      if (initialQuery) {
        $localSearchInput.val(initialQuery);
        $localSearchInput[0].dispatchEvent(new Event('input'));
      }
    }

    // search function;
    var searchFunc = function(path, search_id, content_id, initialQuery) {
      'use strict';

      // start loading animation
      $(".local-search-pop-overlay").remove();
      $("body")
        .append('<div class="search-popup-overlay local-search-pop-overlay">' +
          '<div id="search-loading-icon">' +
          '<i class="fa fa-spinner fa-pulse fa-5x fa-fw"></i>' +
          '</div>' +
          '</div>')
        .css('overflow', 'hidden');
      $("#search-loading-icon").css('margin', '20% auto 0 auto').css('text-align', 'center');

      {% if theme.local_search.unescape %}
        // ref: https://github.com/ForbesLindesay/unescape-html
        var unescapeHtml = function(html) {
          return String(html)
            .replace(/&quot;/g, '"')
            .replace(/&#39;/g, '\'')
            .replace(/&#x3A;/g, ':')
            // replace all the other &#x; chars
            .replace(/&#(\d+);/g, function (m, p) { return String.fromCharCode(p); })
            .replace(/&lt;/g, '<')
            .replace(/&gt;/g, '>')
            .replace(/&amp;/g, '&');
        };
      {% endif %}

      $.ajax({
        url: path,
        dataType: isXml ? "xml" : "json",
        async: true,
        error: function() {
          $(".local-search-pop-overlay").remove();
          $('body').css('overflow', '');
        },
        success: function(res) {
          // get the contents from search data
          isfetched = true;
          $('.popup').detach().appendTo('.header-inner');
          var datas = isXml ? $("entry", res).map(function() {
            return {
              title: $("title", this).text(),
              content: $("content", this).text(),
              url: $("url", this).text()
            };
          }).get() : res;
          var input = document.getElementById(search_id);
          var resultContent = document.getElementById(content_id);
          var inputEventFunction = function() {
            var searchText = input.value.trim().toLowerCase();
            var keywords = searchText.split(/[\s\-]+/);
            if (keywords.length > 1) {
              keywords.push(searchText);
            }
            var resultItems = [];
            if (searchText.length > 0) {
              // perform local searching
              datas.forEach(function(data) {
                var isMatch = false;
                var hitCount = 0;
                var titleHitCount = 0;
                var searchTextCount = 0;
                var title = (data.title || '').trim();
                var titleInLowerCase = title.toLowerCase();
                var rawContent = (data.content || '').trim();
                var content = isXml ? rawContent.replace(/<[^>]+>/g, "") : rawContent;
                {% if theme.local_search.unescape %}
                content = unescapeHtml(content);
                {% endif %}
                var contentInLowerCase = content.toLowerCase();
                var metaText = []
                  .concat(data.tags || [])
                  .concat(data.categories || [])
                  .join(' ')
                  .toLowerCase();
                var articleUrl = decodeURIComponent(data.url);
                var indexOfTitle = [];
                var indexOfContent = [];
                var metaMatchCount = 0;
                // only match articles with not empty titles
                if (title !== '') {
                  keywords.forEach(function(keyword) {
                    function getIndexByWord(word, text, caseSensitive) {
                      var wordLen = word.length;
                      if (wordLen === 0) {
                        return [];
                      }
                      var startPosition = 0, position = [], index = [];
                      if (!caseSensitive) {
                        text = text.toLowerCase();
                        word = word.toLowerCase();
                      }
                      while ((position = text.indexOf(word, startPosition)) > -1) {
                        index.push({position: position, word: word});
                        startPosition = position + wordLen;
                      }
                      return index;
                    }

                    indexOfTitle = indexOfTitle.concat(getIndexByWord(keyword, titleInLowerCase, false));
                    indexOfContent = indexOfContent.concat(getIndexByWord(keyword, contentInLowerCase, false));
                    if (metaText && keyword.length > 0 && metaText.indexOf(keyword) > -1) {
                      metaMatchCount++;
                    }
                  });
                  if (indexOfTitle.length > 0 || indexOfContent.length > 0 || metaMatchCount > 0) {
                    isMatch = true;
                    titleHitCount = indexOfTitle.length;
                    hitCount = indexOfTitle.length + indexOfContent.length + metaMatchCount;
                  }
                }

                // show search results
                if (isMatch) {
                  // sort index by position of keyword
                  [indexOfTitle, indexOfContent].forEach(function (index) {
                    index.sort(function (itemLeft, itemRight) {
                      if (itemRight.position !== itemLeft.position) {
                        return itemRight.position - itemLeft.position;
                      } else {
                        return itemLeft.word.length - itemRight.word.length;
                      }
                    });
                  });

                  // merge hits into slices
                  function mergeIntoSlice(text, start, end, index) {
                    var item = index[index.length - 1];
                    var position = item.position;
                    var word = item.word;
                    var hits = [];
                    var searchTextCountInSlice = 0;
                    while (position + word.length <= end && index.length !== 0) {
                      if (word === searchText) {
                        searchTextCountInSlice++;
                      }
                      hits.push({position: position, length: word.length});
                      var wordEnd = position + word.length;

                      // move to next position of hit
                      index.pop();
                      while (index.length !== 0) {
                        item = index[index.length - 1];
                        position = item.position;
                        word = item.word;
                        if (wordEnd > position) {
                          index.pop();
                        } else {
                          break;
                        }
                      }
                    }
                    searchTextCount += searchTextCountInSlice;
                    return {
                      hits: hits,
                      start: start,
                      end: end,
                      searchTextCount: searchTextCountInSlice
                    };
                  }

                  var slicesOfTitle = [];
                  if (indexOfTitle.length !== 0) {
                    slicesOfTitle.push(mergeIntoSlice(title, 0, title.length, indexOfTitle));
                  }

                  var slicesOfContent = [];
                  while (indexOfContent.length !== 0) {
                    var item = indexOfContent[indexOfContent.length - 1];
                    var position = item.position;
                    var word = item.word;
                    // cut out 100 characters
                    var start = position - 20;
                    var end = position + 80;
                    if (start < 0) {
                      start = 0;
                    }
                    if (end < position + word.length) {
                      end = position + word.length;
                    }
                    if (end > content.length) {
                      end = content.length;
                    }
                    slicesOfContent.push(mergeIntoSlice(content, start, end, indexOfContent));
                  }

                  // sort slices in content by search text's count and hits' count
                  slicesOfContent.sort(function (sliceLeft, sliceRight) {
                    if (sliceLeft.searchTextCount !== sliceRight.searchTextCount) {
                      return sliceRight.searchTextCount - sliceLeft.searchTextCount;
                    } else if (sliceLeft.hits.length !== sliceRight.hits.length) {
                      return sliceRight.hits.length - sliceLeft.hits.length;
                    } else {
                      return sliceLeft.start - sliceRight.start;
                    }
                  });

                  // select top N slices in content
                  var upperBound = parseInt('{{ theme.local_search.top_n_per_article }}');
                  if (upperBound >= 0) {
                    slicesOfContent = slicesOfContent.slice(0, upperBound);
                  }

                  // highlight title and content
                  function highlightKeyword(text, slice) {
                    var result = '';
                    var prevEnd = slice.start;
                    slice.hits.forEach(function (hit) {
                      result += escapeHtml(text.substring(prevEnd, hit.position));
                      var end = hit.position + hit.length;
                      result += '<b class="search-keyword">' + escapeHtml(text.substring(hit.position, end)) + '</b>';
                      prevEnd = end;
                    });
                    result += escapeHtml(text.substring(prevEnd, slice.end));
                    return result;
                  }

                  var resultItem = '';
                  var safeUrl = escapeHtml(articleUrl);

                  if (slicesOfTitle.length !== 0) {
                    resultItem += '<li><a href="' + safeUrl + '" class="search-result-title">' + highlightKeyword(title, slicesOfTitle[0]) + '</a>';
                  } else {
                    resultItem += '<li><a href="' + safeUrl + '" class="search-result-title">' + escapeHtml(title) + '</a>';
                  }

                  if (slicesOfContent.length > 0) {
                    slicesOfContent.forEach(function (slice) {
                      resultItem += '<a href="' + safeUrl + '">' +
                        '<p class="search-result">' + highlightKeyword(content, slice) +
                        '...</p></a>';
                    });
                  } else if (content.length > 0) {
                    resultItem += '<a href="' + safeUrl + '">' +
                      '<p class="search-result">' + escapeHtml(content.substring(0, 100)) +
                      '...</p></a>';
                  }

                  resultItem += '</li>';
                  resultItems.push({
                    item: resultItem,
                    titleHitCount: titleHitCount,
                    searchTextCount: searchTextCount,
                    hitCount: hitCount,
                    id: resultItems.length
                  });
                }
              });
            }
            if (keywords.length === 1 && keywords[0] === "") {
              resultContent.innerHTML = '<div id="no-result"><i class="fa fa-search fa-5x" /></div>';
            } else if (resultItems.length === 0) {
              resultContent.innerHTML = '<div id="no-result"><i class="fa fa-frown-o fa-5x" /></div>';
            } else {
              resultItems.sort(function (resultLeft, resultRight) {
                if (resultLeft.titleHitCount !== resultRight.titleHitCount) {
                  return resultRight.titleHitCount - resultLeft.titleHitCount;
                } else if (resultLeft.searchTextCount !== resultRight.searchTextCount) {
                  return resultRight.searchTextCount - resultLeft.searchTextCount;
                } else if (resultLeft.hitCount !== resultRight.hitCount) {
                  return resultRight.hitCount - resultLeft.hitCount;
                } else {
                  return resultLeft.id - resultRight.id;
                }
              });
              var searchResultList = '<ul class="search-result-list">';
              resultItems.forEach(function (result) {
                searchResultList += result.item;
              });
              searchResultList += '</ul>';
              resultContent.innerHTML = searchResultList;
            }
          };

          if ('auto' === '{{ theme.local_search.trigger }}') {
            input.addEventListener('input', inputEventFunction);
          } else {
            $('.search-icon').click(inputEventFunction);
            input.addEventListener('keypress', function (event) {
              if (event.keyCode === 13) {
                inputEventFunction();
              }
            });
          }

          // remove loading animation
          $(".local-search-pop-overlay").remove();
          $('body').css('overflow', '');

          proceedsearch(initialQuery);
        }
      });
    };

    // handle and trigger popup window;
    $('.popup-trigger').click(function(e) {
      e.stopPropagation();
      if (isfetched === false) {
        searchFunc(path, 'local-search-input', 'local-search-result');
      } else {
        proceedsearch();
      }
    });

    $('.popup-btn-close').click(onPopupClose);
    $('.popup').click(function(e) {
      e.stopPropagation();
    });
    $(document).on('keyup', function (event) {
      var shouldDismissSearchPopup = event.which === 27 &&
        $('.search-popup').is(':visible');
      if (shouldDismissSearchPopup) {
        onPopupClose();
      }
    });

    // Support OpenSearch /?q= query parameter
    (function() {
      var match = location.search.match(/[?&]q=([^&]+)/);
      if (match && match[1]) {
        var initialQuery = decodeURIComponent(match[1].replace(/\+/g, ' '));
        if (initialQuery.trim()) {
          searchFunc(path, 'local-search-input', 'local-search-result', initialQuery);
        }
      }
    })();
    });
  </script>
{% endif %}
